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
        let r = ctx.round
        telegraphDuration = max(1.0, 2.0 - Double(r) * 0.15) + ctx.settings.tvDelay
        liveDuration = max(2.8, 4.5 - Double(r) * 0.25)
        let count = min(2 + r, 7)
        let headY = ctx.avgHeadY, kneeY = ctx.avgKneeY, h = ctx.avgHeight
        var columnWidth: CGFloat = 0
        var finals: [CGRect] = []
        for _ in 0..<count {
            let roll = Int.random(in: 0..<10)
            if roll < 4 && columnWidth < 0.45 {
                let w = CGFloat.random(in: 0.12...0.2)
                columnWidth += w
                finals.append(CGRect(x: CGFloat.random(in: 0...(1 - w)), y: 0, width: w, height: 1))
            } else if roll < 6 {
                // Head-height bar: duck under it.
                let w = CGFloat.random(in: 0.3...0.5)
                let bottom = clamp(headY + h * 0.1, 0.15, 0.6)
                finals.append(CGRect(x: CGFloat.random(in: 0...(1 - w)), y: 0, width: w, height: bottom))
            } else if roll < 7 && !ctx.settings.upperBodyOnly {
                // Knee-height bar: hop or lift your legs.
                let w = CGFloat.random(in: 0.25...0.4)
                let top = clamp(kneeY, 0.5, 0.92)
                finals.append(CGRect(x: CGFloat.random(in: 0...(1 - w)), y: top, width: w, height: 1 - top))
            } else {
                let w = CGFloat.random(in: 0.14...0.26), hh = CGFloat.random(in: 0.18...0.34)
                finals.append(CGRect(x: CGFloat.random(in: 0...(1 - w)), y: CGFloat.random(in: 0.08...(0.92 - hh)), width: w, height: hh))
            }
        }
        boxes = finals.map { f in
            var vx: CGFloat = 0
            if r >= 2 && Bool.random() {
                vx = CGFloat.random(in: 0.05...0.11) * (Bool.random() ? 1 : -1)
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
