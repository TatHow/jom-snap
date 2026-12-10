import CoreGraphics

/// Keeps each player matched to the same person from frame to frame, by position and body size.
struct Track {
    let id: Int
    var pose: Pose
    var lastSeen: Double
}

final class Tracker {
    private(set) var tracks: [Int: Track] = [:]
    /// People in frame that are not matched to a player this frame.
    private(set) var unassigned: [Pose] = []

    func reset() {
        tracks = [:]
        unassigned = []
    }

    func update(poses: [Pose], now: Double, allowNew: Bool, maxTracks: Int) {
        var pairs: [(cost: CGFloat, track: Int, pose: Int)] = []
        for (id, tr) in tracks {
            let age = now - tr.lastSeen
            // Someone who has been out of view for a while can rejoin from further away.
            let limit: CGFloat = age > 1.0 ? 0.45 : 0.22
            for (pi, p) in poses.enumerated() {
                let d = hypot(p.center.x - tr.pose.center.x, p.center.y - tr.pose.center.y)
                let s = abs(p.height - tr.pose.height) / max(tr.pose.height, 0.05)
                let cost = d + 0.15 * s
                if cost < limit { pairs.append((cost, id, pi)) }
            }
        }
        pairs.sort { $0.cost < $1.cost }

        var usedTracks = Set<Int>(), usedPoses = Set<Int>()
        for pair in pairs where !usedTracks.contains(pair.track) && !usedPoses.contains(pair.pose) {
            usedTracks.insert(pair.track)
            usedPoses.insert(pair.pose)
            tracks[pair.track]?.pose = poses[pair.pose]
            tracks[pair.track]?.lastSeen = now
        }

        var rest = poses.enumerated().filter { !usedPoses.contains($0.offset) }.map(\.element)
        rest.sort { $0.height > $1.height }
        unassigned = []
        for p in rest {
            if allowNew, tracks.count < maxTracks, p.isFullEnough, let id = (0..<maxTracks).first(where: { tracks[$0] == nil }) {
                tracks[id] = Track(id: id, pose: p, lastSeen: now)
            } else if p.isFullEnough {
                unassigned.append(p)
            }
        }
    }

    func prune(now: Double, maxAge: Double) {
        tracks = tracks.filter { now - $0.value.lastSeen <= maxAge }
    }

    func keepOnly(_ ids: Set<Int>) {
        tracks = tracks.filter { ids.contains($0.key) }
    }

    /// Face recognition found two players' people the wrong way round: swap what each track follows.
    func swap(_ a: Int, _ b: Int) {
        guard let ta = tracks[a], let tb = tracks[b] else { return }
        tracks[a] = Track(id: a, pose: tb.pose, lastSeen: tb.lastSeen)
        tracks[b] = Track(id: b, pose: ta.pose, lastSeen: ta.lastSeen)
    }

    /// Adds a new player track for a person who joined mid-match.
    func add(pose: Pose, now: Double, maxTracks: Int) -> Int? {
        guard let id = (0..<maxTracks).first(where: { tracks[$0] == nil }) else { return nil }
        tracks[id] = Track(id: id, pose: pose, lastSeen: now)
        return id
    }
}

// MARK: - Body gestures

enum BodyGesture: Hashable {
    case handsUp, handsOnHead, tPose, armsCrossed
}

enum Gestures {
    static func bothHandsUp(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let top = p.head ?? p.shoulderMid else { return false }
        return lw.y < top.y && rw.y < top.y
    }

    static func handsOnHead(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let head = p.head, let sh = p.shoulderMid else { return false }
        let near = p.height * 0.16
        let lNear = hypot(lw.x - head.x, lw.y - head.y) < near
        let rNear = hypot(rw.x - head.x, rw.y - head.y) < near
        return lNear && rNear && lw.y < sh.y && rw.y < sh.y
    }

    static func tPose(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let ls = p[.leftShoulder], let rs = p[.rightShoulder] else { return false }
        let tol = p.height * 0.07
        let reach = p.height * 0.25
        return abs(lw.y - ls.y) < tol && abs(rw.y - rs.y) < tol && abs(lw.x - ls.x) > reach && abs(rw.x - rs.x) > reach
    }

    /// Forearms crossed in a big X in front of the chest (the "time out" sign), used for pause.
    /// No game asks for this pose, and it has to be held, so it doesn't fire by accident.
    static func armsCrossed(_ p: Pose) -> Bool {
        guard let lw = p[.leftWrist], let rw = p[.rightWrist], let ls = p[.leftShoulder], let rs = p[.rightShoulder],
              let le = p[.leftElbow], let re = p[.rightElbow] else { return false }
        let h = p.height
        let shoulderY = (ls.y + rs.y) / 2
        // Each wrist has crossed past the middle to the other side of the body...
        let mid = (ls.x + rs.x) / 2
        let leftSide: CGFloat = ls.x < rs.x ? -1 : 1
        let lwCrossed = (lw.x - mid) * leftSide < -h * 0.02
        let rwCrossed = (rw.x - mid) * leftSide > h * 0.02
        // ...the elbows stay on their own side (so it's an X, not arms hanging down)...
        let elbowsOut = (le.x - mid) * leftSide > 0 && (re.x - mid) * leftSide < 0
        // ...and the wrists are up in front of the chest or face, not down at the waist.
        let wristsHigh = lw.y < shoulderY + h * 0.22 && rw.y < shoulderY + h * 0.22
            && lw.y > shoulderY - h * 0.25 && rw.y > shoulderY - h * 0.25
        return lwCrossed && rwCrossed && elbowsOut && wristsHigh
    }

    static func isActive(_ g: BodyGesture, _ p: Pose) -> Bool {
        switch g {
        case .handsUp: return bothHandsUp(p)
        case .handsOnHead: return handsOnHead(p)
        case .tPose: return tPose(p)
        case .armsCrossed: return armsCrossed(p)
        }
    }

    /// A wrist raised above its shoulder (starts the menu cursor).
    static func raisedWrist(_ p: Pose) -> CGPoint? {
        var best: CGPoint?
        if let w = p[.leftWrist], let s = p[.leftShoulder], w.y < s.y { best = w }
        if let w = p[.rightWrist], let s = p[.rightShoulder], w.y < s.y, w.y < (best?.y ?? 2) { best = w }
        return best
    }

    /// The higher wrist while it is above the hips (keeps the cursor going once started).
    static func activeWrist(_ p: Pose) -> CGPoint? {
        guard let hip = p.hipMid else { return raisedWrist(p) }
        let wrists = [p[.leftWrist], p[.rightWrist]].compactMap { $0 }.filter { $0.y < hip.y - 0.02 }
        return wrists.min(by: { $0.y < $1.y })
    }

    /// Maps a wrist to a screen position relative to the body, so a player far from the camera can still reach every tile.
    static func cursor(for wrist: CGPoint, in p: Pose) -> CGPoint? {
        guard let sm = p.shoulderMid, let hm = p.hipMid else { return nil }
        let torso = max(0.04, hm.y - sm.y)
        let dx = (wrist.x - sm.x) / torso
        let dy = (wrist.y - sm.y) / torso
        return CGPoint(x: min(1, max(0, 0.5 + dx * 0.33)), y: min(1, max(0, 0.45 + dy * 0.45)))
    }
}
