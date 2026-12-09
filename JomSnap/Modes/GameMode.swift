import SwiftUI

enum ModeKind: String, CaseIterable, Identifiable {
    case boxDodge

    var id: String { rawValue }
    var title: String { "Box Dodge" }
    var howTo: String { "Boxes appear. Get every body part out of them before the snap!" }
    var symbol: String { "square.stack.3d.down.forward.fill" }

    func make() -> GameMode { BoxDodgeMode() }
}

enum RoundPhase {
    case telegraph, live, frozen
}

struct RoundContext {
    let round: Int
    let roundsInMode: Int
    let players: [Player]
    let settings: GameSettings

    var poses: [Pose] { players.compactMap(\.pose) }

    var avgHeight: CGFloat {
        let hs = poses.map(\.height)
        return hs.isEmpty ? 0.7 : hs.reduce(0, +) / CGFloat(hs.count)
    }

    var avgHeadY: CGFloat {
        let ys = poses.compactMap { $0.head?.y }
        return ys.isEmpty ? 0.25 : ys.reduce(0, +) / CGFloat(ys.count)
    }

    var avgFootY: CGFloat {
        let ys = poses.compactMap(\.footY)
        return ys.isEmpty ? min(0.97, avgHeadY + avgHeight * 0.88) : ys.reduce(0, +) / CGFloat(ys.count)
    }

    var avgKneeY: CGFloat {
        let ys = poses.flatMap { [$0[.leftKnee]?.y, $0[.rightKnee]?.y].compactMap { $0 } }
        return ys.isEmpty ? avgFootY - avgHeight * 0.24 : ys.reduce(0, +) / CGFloat(ys.count)
    }
}

protocol GameMode: AnyObject {
    var kind: ModeKind { get }
    var telegraphDuration: Double { get }
    var liveDuration: Double { get }
    var needsOutlines: Bool { get }
    func startRound(_ ctx: RoundContext)
    func tick(phase: RoundPhase, elapsed: Double, players: [Player])
    func items(phase: RoundPhase, progress: Double) -> [DrawItem]
    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult]
    func banner(phase: RoundPhase) -> String
}

extension GameMode {
    var needsOutlines: Bool { false }
    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {}
}

func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(hi, max(lo, v)) }

// MARK: - Box Dodge

final class BoxDodgeMode: GameMode {
    let kind = ModeKind.boxDodge
    private(set) var telegraphDuration = 2.0
    private(set) var liveDuration = 4.0
    var needsOutlines: Bool { true }

    private struct MovingBox { var start: CGRect; var vx: CGFloat }
    private var boxes: [MovingBox] = []

    func startRound(_ ctx: RoundContext) {
        // Kid-friendly: few small boxes, long warnings, and a slow ramp.
        let r = ctx.round
        telegraphDuration = max(1.8, 2.8 - Double(r) * 0.1) + ctx.settings.tvDelay
        liveDuration = max(3.5, 5.0 - Double(r) * 0.15)
        let count = min(1 + r / 2, 4)
        let headY = ctx.avgHeadY, footY = ctx.avgFootY, h = ctx.avgHeight
        let top = clamp(headY - h * 0.08, 0.04, 0.6)
        let bottom = clamp(ctx.settings.upperBodyOnly ? headY + h * 0.5 : footY, top + 0.2, 0.98)
        var finals: [CGRect] = []
        for i in 0..<count {
            var placed: CGRect?
            for _ in 0..<12 {
                var candidate: CGRect
                if r >= 3 && i == 0 && Int.random(in: 0..<3) == 0 {
                    // A small head-height box to duck under.
                    let w = CGFloat.random(in: 0.13...0.18)
                    let hh = clamp(headY + h * 0.06, 0.12, 0.45) - 0.02
                    candidate = CGRect(x: CGFloat.random(in: 0.05...(0.95 - w)), y: 0.02, width: w, height: max(0.1, hh))
                } else {
                    let w = CGFloat.random(in: 0.08...0.12)
                    let hh = CGFloat.random(in: 0.12...0.18)
                    let y = CGFloat.random(in: top...max(top, bottom - hh))
                    candidate = CGRect(x: CGFloat.random(in: 0.04...(0.96 - w)), y: y, width: w, height: hh)
                }
                if !finals.contains(where: { $0.insetBy(dx: -0.04, dy: -0.04).intersects(candidate) }) {
                    placed = candidate
                    break
                }
            }
            if let placed { finals.append(placed) }
        }
        boxes = finals.map { f in
            var vx: CGFloat = 0
            if r >= 4 && Bool.random() {
                vx = CGFloat.random(in: 0.02...0.05) * (Bool.random() ? 1 : -1)
            }
            let start = f.offsetBy(dx: -vx * CGFloat(liveDuration), dy: 0)
            return MovingBox(start: start, vx: vx)
        }
    }

    private func rect(_ b: MovingBox, t: Double) -> CGRect {
        b.start.offsetBy(dx: b.vx * CGFloat(t), dy: 0)
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        switch phase {
        case .telegraph:
            return boxes.map { .box($0.start, solid: false, alpha: 0.3 + 0.7 * progress) }
        case .live:
            return boxes.map { .box(rect($0, t: progress * liveDuration), solid: true, alpha: 1) }
        case .frozen:
            return boxes.map { .box(rect($0, t: liveDuration), solid: true, alpha: 1) }
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let finals = boxes.map { rect($0, t: liveDuration) }
        let parts = BodyPart.scored(upperBodyOnly: settings.upperBodyOnly)
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            var hit = Set<BodyPart>()
            for part in parts {
                let pts = part.joints.compactMap { pose[$0] }
                if pts.contains(where: { pt in finals.contains { $0.contains(pt) } }) { hit.insert(part) }
            }
            // Outline check: a box holding 15%+ of the player's outline catches the nearest body part.
            if let outline = outlines[p.id], outline.count > 20 {
                for box in finals {
                    let inside = outline.filter { box.contains($0) }.count
                    if Double(inside) / Double(outline.count) >= 0.15 {
                        let candidates = parts.filter { !hit.contains($0) }.compactMap { part -> (BodyPart, CGFloat)? in
                            let ds = part.joints.compactMap { pose[$0] }.map { dist($0, box) }
                            guard let d = ds.min() else { return nil }
                            return (part, d)
                        }
                        if let nearest = candidates.min(by: { $0.1 < $1.1 }), nearest.1 < pose.height * 0.12 {
                            hit.insert(nearest.0)
                        }
                    }
                }
            }
            var r = RoundResult()
            r.streakEligible = true
            let visible = parts.filter { part in part.joints.contains { pose[$0] != nil } }
            for part in visible {
                let pts = part.joints.compactMap { pose[$0] }
                if hit.contains(part) { r.hitPoints += pts } else { r.goodPoints += pts }
            }
            if hit.isEmpty {
                r.clean = true
                r.bonus = 5
                r.note = "Clean!"
            } else {
                r.delta = -hit.reduce(0) { $0 + $1.penalty }
                r.note = hit.contains(.head) ? "Head shot!" : "Caught!"
            }
            out[p.id] = r
        }
        return out
    }

    private func dist(_ p: CGPoint, _ r: CGRect) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return hypot(dx, dy)
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Boxes incoming..."
        case .live: return "DODGE!"
        case .frozen: return "SNAP!"
        }
    }
}
