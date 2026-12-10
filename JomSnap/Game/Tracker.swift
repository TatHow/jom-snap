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

        // Pick lost players back up. Standing up, lying down or crawling across the room moves a body and
        // changes how tall it looks too much for the frame-to-frame match above, and that player then stayed
        // lost for the rest of the match while their body sat there unmatched. During a match nearly everyone
        // in view is a player, so a player lost for a moment takes the nearest body left over, reaching further
        // the longer they've been lost. If two players end up the wrong way round, the face check at the next
        // snapshot swaps them back.
        if !allowNew {
            var late: [(cost: CGFloat, track: Int, pose: Int)] = []
            for (id, tr) in tracks where !usedTracks.contains(id) {
                let age = now - tr.lastSeen
                guard age >= 0.3 else { continue }
                let reach = min(1.5, 0.5 + 0.6 * CGFloat(age))
                for (pi, p) in poses.enumerated() where !usedPoses.contains(pi) && p.points.count >= 5 {
                    let d = hypot(p.center.x - tr.pose.center.x, p.center.y - tr.pose.center.y)
                    if d < reach { late.append((d, id, pi)) }
                }
            }
            late.sort { $0.cost < $1.cost }
            for pair in late where !usedTracks.contains(pair.track) && !usedPoses.contains(pair.pose) {
                usedTracks.insert(pair.track)
                usedPoses.insert(pair.pose)
                tracks[pair.track]?.pose = poses[pair.pose]
                tracks[pair.track]?.lastSeen = now
            }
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

    /// Where the main player's pointing hand really is (camera coordinates), or nil if it isn't up.
    /// The right hand, or the left one if the right can't be seen. The point sits a little past the wrist,
    /// toward the fingers. The forearm has to be raised (wrist above the elbow), so a hand resting at
    /// someone's side never picks anything by accident.
    static func pointingHand(_ p: Pose, mirrored: Bool) -> CGPoint? {
        // A mirrored picture swaps which side Vision calls right and left.
        let right: (Joint, Joint) = mirrored ? (.leftWrist, .leftElbow) : (.rightWrist, .rightElbow)
        let left: (Joint, Joint) = mirrored ? (.rightWrist, .rightElbow) : (.leftWrist, .leftElbow)
        // The left hand only takes over when the right one isn't seen at all.
        let (w, e) = p[right.0] != nil ? right : left
        guard let wrist = p[w] else { return nil }
        guard let elbow = p[e] else { return wrist }
        guard wrist.y < elbow.y + p.height * 0.02 else { return nil }
        return CGPoint(x: wrist.x + (wrist.x - elbow.x) * 0.3, y: wrist.y + (wrist.y - elbow.y) * 0.3)
    }
}
