import SwiftUI

enum ModeKind: String, CaseIterable, Identifiable {
    case boxDodge, touchZones

    var id: String { rawValue }

    var title: String {
        switch self {
        case .boxDodge: return "Box Dodge"
        case .touchZones: return "Touch Zones"
        }
    }

    var howTo: String {
        switch self {
        case .boxDodge: return "Boxes pop up. Wiggle out of them before the camera snaps!"
        case .touchZones: return "Bubbles appear around you. Put the named body part inside your bubble!"
        }
    }

    var scoring: String {
        switch self {
        case .boxDodge: return "Head −3 · Body −2 · Arms & legs −1 · Clean round +5"
        case .touchZones: return "+3 for each bubble · +3 bonus for getting them all"
        }
    }

    var symbol: String {
        switch self {
        case .boxDodge: return "shippingbox.fill"
        case .touchZones: return "hand.point.up.left.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .boxDodge: return [Color(red: 1.0, green: 0.55, blue: 0.1), Color(red: 1.0, green: 0.22, blue: 0.45)]
        case .touchZones: return [Color(red: 0.1, green: 0.85, blue: 0.75), Color(red: 0.2, green: 0.45, blue: 1.0)]
        }
    }

    func make() -> GameMode {
        switch self {
        case .boxDodge: return BoxDodgeMode()
        case .touchZones: return TouchZonesMode()
        }
    }
}

/// Where the game tiles sit, in normalized screen coordinates. Big targets: each tile is well over a sixth of the screen.
enum MenuLayout {
    static func rect(_ i: Int, count: Int = ModeKind.allCases.count) -> CGRect {
        let margin: CGFloat = count > 2 ? 0.04 : 0.06, gap: CGFloat = count > 2 ? 0.025 : 0.04
        let w = (1 - 2 * margin - gap * CGFloat(count - 1)) / CGFloat(count)
        return CGRect(x: margin + CGFloat(i) * (w + gap), y: 0.28, width: w, height: 0.58)
    }

    static func tileIndex(at p: CGPoint, count: Int = ModeKind.allCases.count) -> Int? {
        (0..<count).first { rect($0, count: count).contains(p) }
    }
}

enum RoundPhase {
    case telegraph, live, frozen
}

struct RoundContext {
    let round: Int
    let roundsInMode: Int
    let players: [Player]
    let settings: GameSettings
    var stage: BoxStage = .jellyPark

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

// MARK: - Box Dodge stages

enum BoxTheme: String, Codable {
    case jelly, fruit, gift, robot
}

struct BoxLook {
    let theme: BoxTheme
    let variant: Int
}

enum BoxStage: Int, CaseIterable, Identifiable {
    case jellyPark, fruitStall, giftFactory, robotLab

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .jellyPark: return "Jelly Park"
        case .fruitStall: return "Fruit Stall"
        case .giftFactory: return "Gift Factory"
        case .robotLab: return "Robot Lab"
        }
    }

    var blurb: String {
        switch self {
        case .jellyPark: return "Wobbly jellies slide side to side"
        case .fruitStall: return "Durians and friends roll faster"
        case .giftFactory: return "Presents bounce all over!"
        case .robotLab: return "Speedy bots everywhere!"
        }
    }

    var stars: Int { rawValue + 1 }
    var theme: BoxTheme { [BoxTheme.jelly, .fruit, .gift, .robot][rawValue] }

    var colors: [Color] {
        switch self {
        case .jellyPark: return [Color(red: 1.0, green: 0.55, blue: 0.75), Color(red: 0.6, green: 0.45, blue: 1.0)]
        case .fruitStall: return [Color(red: 0.6, green: 0.85, blue: 0.2), Color(red: 0.95, green: 0.6, blue: 0.1)]
        case .giftFactory: return [Color(red: 1.0, green: 0.35, blue: 0.35), Color(red: 0.25, green: 0.5, blue: 1.0)]
        case .robotLab: return [Color(red: 0.3, green: 0.85, blue: 1.0), Color(red: 0.25, green: 0.3, blue: 0.6)]
        }
    }

    /// Boxes on screen in a given round (0-based).
    func boxCount(round r: Int) -> Int {
        switch self {
        case .jellyPark: return min(1 + r / 3, 2)
        case .fruitStall: return min(1 + r / 2, 3)
        case .giftFactory: return min(2 + r / 3, 3)
        case .robotLab: return min(2 + r / 2, 4)
        }
    }

    var speed: ClosedRange<CGFloat> {
        switch self {
        case .jellyPark: return 0.06...0.09
        case .fruitStall: return 0.08...0.12
        case .giftFactory: return 0.08...0.13
        case .robotLab: return 0.1...0.16
        }
    }

    /// Whether boxes also move up and down (bouncing diagonally).
    var diagonal: Bool { self == .giftFactory || self == .robotLab }
}

final class BoxDodgeMode: GameMode {
    let kind = ModeKind.boxDodge
    private(set) var telegraphDuration = 2.6
    private(set) var liveDuration = 4.0
    var needsOutlines: Bool { true }
    private(set) var stage: BoxStage = .jellyPark

    private struct MovingBox { var origin: CGRect; var vx: CGFloat; var vy: CGFloat; var look: BoxLook }
    private var boxes: [MovingBox] = []
    private var xRange: ClosedRange<CGFloat> = 0.03...0.97
    private var yRange: ClosedRange<CGFloat> = 0.1...0.95

    func startRound(_ ctx: RoundContext) {
        // Kid-friendly: boxes move from the start, but slowly, with a long warning where you can watch them move.
        stage = ctx.stage
        let r = ctx.round
        telegraphDuration = max(2.0, 2.8 - Double(r) * 0.08) + ctx.settings.tvDelay
        liveDuration = max(3.2, 4.2 - Double(r) * 0.1)
        let headY = ctx.avgHeadY, footY = ctx.avgFootY, h = ctx.avgHeight
        let top = clamp(headY - h * 0.1, 0.04, 0.6)
        let bottom = clamp(ctx.settings.upperBodyOnly ? headY + h * 0.55 : footY + 0.02, top + 0.25, 0.98)
        xRange = 0.03...0.97
        yRange = top...bottom
        let speedUp = 1 + CGFloat(r) * 0.04
        var placed: [CGRect] = []
        boxes = []
        for i in 0..<stage.boxCount(round: r) {
            let w = CGFloat.random(in: 0.09...0.13), hh = CGFloat.random(in: 0.13...0.19)
            var rect = CGRect(x: 0.5, y: top, width: w, height: hh)
            for _ in 0..<12 {
                rect.origin = CGPoint(x: CGFloat.random(in: 0.03...(0.97 - w)), y: CGFloat.random(in: top...max(top, bottom - hh)))
                if !placed.contains(where: { $0.insetBy(dx: -0.05, dy: -0.05).intersects(rect) }) { break }
            }
            placed.append(rect)
            let v = CGFloat.random(in: stage.speed) * speedUp * (Bool.random() ? 1 : -1)
            let vy = stage.diagonal ? CGFloat.random(in: stage.speed) * 0.6 * (Bool.random() ? 1 : -1) : 0
            boxes.append(MovingBox(origin: rect, vx: v, vy: vy, look: BoxLook(theme: stage.theme, variant: i + Int.random(in: 0..<4))))
        }
    }

    /// Bounces a coordinate back and forth inside lo...hi.
    private func reflect(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        let span = hi - lo
        guard span > 0 else { return lo }
        var m = (v - lo).truncatingRemainder(dividingBy: 2 * span)
        if m < 0 { m += 2 * span }
        return lo + (m <= span ? m : 2 * span - m)
    }

    private func rect(_ b: MovingBox, t: Double) -> CGRect {
        let w = b.origin.width, h = b.origin.height
        let x = reflect(b.origin.minX + b.vx * CGFloat(t), xRange.lowerBound, xRange.upperBound - w)
        let y = reflect(b.origin.minY + b.vy * CGFloat(t), yRange.lowerBound, max(yRange.lowerBound, yRange.upperBound - h))
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private var endTime: Double { telegraphDuration + liveDuration }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        switch phase {
        case .telegraph:
            let t = progress * telegraphDuration
            return boxes.map { .box(rect($0, t: t), solid: false, alpha: 0.35 + 0.65 * progress, look: $0.look) }
        case .live:
            let t = telegraphDuration + progress * liveDuration
            return boxes.map { .box(rect($0, t: t), solid: true, alpha: 1, look: $0.look) }
        case .frozen:
            return boxes.map { .box(rect($0, t: endTime), solid: true, alpha: 1, look: $0.look) }
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let finals = boxes.map { rect($0, t: endTime) }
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
        case .telegraph: return "Watch them move..."
        case .live: return "DODGE!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Touch Zones

final class TouchZonesMode: GameMode {
    let kind = ModeKind.touchZones
    private(set) var telegraphDuration = 2.5
    private(set) var liveDuration = 4.5

    enum Part: CaseIterable {
        case leftHand, rightHand, head, leftFoot, rightFoot, leftKnee, rightKnee

        var joint: Joint {
            switch self {
            case .leftHand: return .leftWrist
            case .rightHand: return .rightWrist
            case .head: return .nose
            case .leftFoot: return .leftAnkle
            case .rightFoot: return .rightAnkle
            case .leftKnee: return .leftKnee
            case .rightKnee: return .rightKnee
            }
        }

        var label: String {
            switch self {
            case .leftHand: return "Left hand"
            case .rightHand: return "Right hand"
            case .head: return "Head"
            case .leftFoot: return "Left foot"
            case .rightFoot: return "Right foot"
            case .leftKnee: return "Left knee"
            case .rightKnee: return "Right knee"
            }
        }

        var symbol: String {
            switch self {
            case .leftHand, .rightHand: return "hand.raised.fill"
            case .head: return "face.smiling.inverse"
            case .leftFoot, .rightFoot: return "shoeprints.fill"
            case .leftKnee, .rightKnee: return "figure.step"
            }
        }

        var isLeg: Bool { [Part.leftFoot, .rightFoot, .leftKnee, .rightKnee].contains(self) }
        var isLeft: Bool { [Part.leftHand, .leftFoot, .leftKnee].contains(self) }
    }

    struct Target {
        let player: Int
        let part: Part
        let center: CGPoint
        let radius: CGFloat
    }

    private var targets: [Target] = []

    func startRound(_ ctx: RoundContext) {
        // Kid-friendly: one bubble each at first, two from round 3, three from round 6. Big bubbles, long warnings.
        let r = ctx.round
        telegraphDuration = max(1.8, 2.8 - Double(r) * 0.1) + ctx.settings.tvDelay
        liveDuration = max(3.5, 5.0 - Double(r) * 0.15)
        let perPlayer = r >= 5 ? 3 : (r >= 2 ? 2 : 1)
        targets = []
        for p in ctx.players {
            guard let pose = p.pose else { continue }
            var options = Part.allCases.shuffled()
            if ctx.settings.upperBodyOnly || r < 2 { options.removeAll { $0.isLeg } }
            var chosen: [Part] = []
            for part in options where chosen.count < perPlayer {
                // Can't lift both legs at once.
                if part.isLeg && chosen.contains(where: { $0.isLeg }) { continue }
                if let c = place(part, pose: pose, existing: targets.filter { $0.player == p.id }.map(\.center)) {
                    chosen.append(part)
                    targets.append(Target(player: p.id, part: part, center: c, radius: max(0.04, pose.height * 0.09)))
                }
            }
        }
    }

    /// Places a bubble where that body part can comfortably reach, from the player's current pose.
    private func place(_ part: Part, pose: Pose, existing: [CGPoint]) -> CGPoint? {
        let h = pose.height
        func outward(_ left: Bool) -> CGFloat {
            guard let ls = pose[.leftShoulder], let rs = pose[.rightShoulder] else { return left ? -1 : 1 }
            let s: CGFloat = ls.x < rs.x ? -1 : 1
            return left ? s : -s
        }
        for _ in 0..<8 {
            var c: CGPoint?
            switch part {
            case .leftHand, .rightHand:
                guard let sh = pose[part.isLeft ? .leftShoulder : .rightShoulder] else { return nil }
                let a = CGFloat.random(in: -0.2...1.3)
                let len = h * CGFloat.random(in: 0.26...0.34)
                c = CGPoint(x: sh.x + outward(part.isLeft) * cos(a) * len, y: sh.y - sin(a) * len)
            case .head:
                guard let nose = pose[.nose] else { return nil }
                c = CGPoint(x: nose.x + h * CGFloat.random(in: -0.12...0.12), y: nose.y + h * CGFloat.random(in: 0...0.08))
            case .leftFoot, .rightFoot:
                guard let an = pose[part.isLeft ? .leftAnkle : .rightAnkle] else { return nil }
                c = CGPoint(x: an.x + outward(part.isLeft) * h * CGFloat.random(in: 0.05...0.15), y: an.y - h * CGFloat.random(in: 0...0.08))
            case .leftKnee, .rightKnee:
                guard let kn = pose[part.isLeft ? .leftKnee : .rightKnee] else { return nil }
                c = CGPoint(x: kn.x + outward(part.isLeft) * h * 0.03, y: kn.y - h * 0.12)
            }
            guard let pt = c else { return nil }
            let clamped = CGPoint(x: clamp(pt.x, 0.06, 0.94), y: clamp(pt.y, 0.1, 0.92))
            if !existing.contains(where: { hypot($0.x - clamped.x, $0.y - clamped.y) < h * 0.18 }) { return clamped }
        }
        return nil
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        targets.map { t in
            .target(center: t.center, radius: t.radius, label: t.part.label, symbol: t.part.symbol,
                    player: t.player, solid: phase != .telegraph)
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            let mine = targets.filter { $0.player == p.id }
            guard !mine.isEmpty else { continue }
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            var r = RoundResult()
            var got = 0
            for t in mine {
                guard let pt = pose[t.part.joint] else { continue }
                if hypot(pt.x - t.center.x, pt.y - t.center.y) <= t.radius * 1.4 {
                    got += 1
                    r.goodPoints.append(pt)
                } else {
                    r.hitPoints.append(pt)
                }
            }
            r.delta = got * 3
            if got == mine.count {
                r.bonus = 3
                r.clean = true
                r.note = "Perfect!"
            } else {
                r.note = got == 0 ? "So close!" : "\(got) of \(mine.count)!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Find your bubbles..."
        case .live: return "REACH!"
        case .frozen: return "SNAP!"
        }
    }
}
