import SwiftUI

// The games added in v1.7. Every mode uses the same engine: shapes on screen, body tracking,
// a snapshot, and scoring by body part. Positions are normalized to the camera image (0...1);
// sizes are in camera-height units, with `aspect` (width / height) used to keep circles round.

// MARK: - Shared helpers

/// Distance between two normalized points, in camera-height units.
func hdist(_ p: CGPoint, _ q: CGPoint, _ aspect: CGFloat) -> CGFloat {
    hypot((p.x - q.x) * aspect, p.y - q.y)
}

/// Bounces a value back and forth inside lo...hi.
func bounce(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
    let span = hi - lo
    guard span > 0 else { return lo }
    var m = (v - lo).truncatingRemainder(dividingBy: 2 * span)
    if m < 0 { m += 2 * span }
    return lo + (m <= span ? m : 2 * span - m)
}

enum Judge {
    /// Body parts with at least one joint passing `test`.
    static func partsHit(_ pose: Pose, parts: [BodyPart], test: (CGPoint) -> Bool) -> Set<BodyPart> {
        var hit = Set<BodyPart>()
        for part in parts where part.joints.compactMap({ pose[$0] }).contains(where: test) { hit.insert(part) }
        return hit
    }

    static func penalty(_ hit: Set<BodyPart>) -> Int { hit.reduce(0) { $0 + $1.penalty } }

    static func points(_ hit: Set<BodyPart>, _ pose: Pose) -> [CGPoint] {
        hit.flatMap { $0.joints.compactMap { pose[$0] } }
    }

    /// Body height in camera-height units, from shoulder width (works close up, where feet are out of frame).
    static func bodyHeight(_ pose: Pose, aspect: CGFloat, fallback: CGFloat) -> CGFloat {
        guard let l = pose[.leftShoulder], let r = pose[.rightShoulder] else { return fallback }
        return clamp(hdist(l, r, aspect) * 4.2, 0.25, 1.6)
    }
}

extension RoundContext {
    /// Top and bottom of the area where players' bodies are (normalized y).
    var playArea: (top: CGFloat, bottom: CGFloat) {
        let top = clamp(avgHeadY - 0.14 * hf, 0.04, 0.6)
        let bottom = upperBody ? clamp(avgHeadY + 0.5 * hf, top + 0.25, 0.98) : clamp(avgFootY + 0.02, top + 0.3, 0.98)
        return (top, bottom)
    }
}

// MARK: - Pose templates (Hole in the Wall cut-outs, Mirror Me's Jom Bot)

struct PoseTemplate {
    let name: String
    /// Uses the legs, so it is skipped in tabletop and upper-body play.
    let fullBody: Bool
    /// Joint offsets from the neck, in body heights (x to the right of the screen, y down).
    let points: [Joint: CGPoint]

    private static let base: [Joint: CGPoint] = [
        .nose: CGPoint(x: 0, y: -0.1), .neck: .zero,
        .leftShoulder: CGPoint(x: -0.11, y: 0.02), .rightShoulder: CGPoint(x: 0.11, y: 0.02),
        .root: CGPoint(x: 0, y: 0.36), .leftHip: CGPoint(x: -0.07, y: 0.36), .rightHip: CGPoint(x: 0.07, y: 0.36),
        .leftKnee: CGPoint(x: -0.08, y: 0.62), .rightKnee: CGPoint(x: 0.08, y: 0.62),
        .leftAnkle: CGPoint(x: -0.09, y: 0.88), .rightAnkle: CGPoint(x: 0.09, y: 0.88),
    ]

    private static func make(_ name: String, le: (CGFloat, CGFloat), lw: (CGFloat, CGFloat),
                             re: (CGFloat, CGFloat)? = nil, rw: (CGFloat, CGFloat)? = nil,
                             legs: [Joint: CGPoint] = [:]) -> PoseTemplate {
        var p = base
        p[.leftElbow] = CGPoint(x: le.0, y: le.1)
        p[.leftWrist] = CGPoint(x: lw.0, y: lw.1)
        p[.rightElbow] = re.map { CGPoint(x: $0.0, y: $0.1) } ?? CGPoint(x: -le.0, y: le.1)
        p[.rightWrist] = rw.map { CGPoint(x: $0.0, y: $0.1) } ?? CGPoint(x: -lw.0, y: lw.1)
        for (j, v) in legs { p[j] = v }
        return PoseTemplate(name: name, fullBody: !legs.isEmpty, points: p)
    }

    static let all: [PoseTemplate] = [
        make("Soldier", le: (-0.13, 0.18), lw: (-0.14, 0.33)),
        make("Y", le: (-0.17, -0.12), lw: (-0.24, -0.27)),
        make("T", le: (-0.26, 0.02), lw: (-0.41, 0.02)),
        make("Muscles", le: (-0.26, 0.03), lw: (-0.25, -0.14)),
        make("Wave", le: (-0.14, -0.13), lw: (-0.16, -0.29), re: (0.13, 0.18), rw: (0.14, 0.33)),
        make("Teapot", le: (-0.22, 0.2), lw: (-0.1, 0.34), re: (0.24, -0.02), rw: (0.36, -0.14)),
        make("Star", le: (-0.17, -0.12), lw: (-0.24, -0.27),
             legs: [.leftKnee: CGPoint(x: -0.15, y: 0.6), .rightKnee: CGPoint(x: 0.15, y: 0.6),
                    .leftAnkle: CGPoint(x: -0.25, y: 0.85), .rightAnkle: CGPoint(x: 0.25, y: 0.85)]),
        make("Flamingo", le: (-0.26, 0.02), lw: (-0.41, 0.02),
             legs: [.leftKnee: CGPoint(x: -0.12, y: 0.5), .leftAnkle: CGPoint(x: -0.03, y: 0.66)]),
    ]

    static func pick(upperBody: Bool, round: Int, avoid: String?) -> PoseTemplate {
        // Easy shapes first, then anything.
        let pool = all.filter { (!upperBody || !$0.fullBody) && $0.name != avoid }
        let easy = pool.filter { ["Soldier", "Y", "T"].contains($0.name) }
        return ((round < 2 ? easy : pool).randomElement()) ?? all[0]
    }
}

// MARK: - Hole in the Wall

final class HoleInWallMode: GameMode {
    let kind = ModeKind.holeInWall
    private(set) var telegraphDuration = 3.0
    private(set) var liveDuration = 3.0

    private struct Hole { let playerID: Int; let neck: CGPoint; let segs: [Seg] }
    private var holes: [Hole] = []
    private var template = PoseTemplate.all[0]
    private var aspect: CGFloat = 16.0 / 9.0
    private var upper = false

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        template = PoseTemplate.pick(upperBody: upper, round: ctx.round, avoid: template.name)
        telegraphDuration = max(2.2, 3.2 - Double(ctx.round) * 0.12) + ctx.settings.tvDelay
        liveDuration = max(2.2, 3.2 - Double(ctx.round) * 0.1)
        holes = []
        let players = ctx.players.filter { $0.pose != nil }
        if players.isEmpty {
            let h = ctx.unit
            holes = [Hole(playerID: -1, neck: CGPoint(x: 0.5, y: 0.3), segs: segs(neck: CGPoint(x: 0.5, y: 0.3), h: h))]
            return
        }
        for p in players {
            guard let pose = p.pose else { continue }
            let h = Judge.bodyHeight(pose, aspect: aspect, fallback: ctx.unit)
            let neck = pose[.neck] ?? pose.shoulderMid ?? pose.center
            holes.append(Hole(playerID: p.id, neck: neck, segs: segs(neck: neck, h: h)))
        }
    }

    /// The cut-out: thick capsules along the template's bones, a round head and a wide torso.
    private func segs(neck: CGPoint, h: CGFloat) -> [Seg] {
        func pt(_ j: Joint) -> CGPoint? {
            guard let o = template.points[j] else { return nil }
            return CGPoint(x: neck.x + o.x * h / aspect, y: neck.y + o.y * h)
        }
        var out: [Seg] = []
        if let n = pt(.nose) { out.append(Seg(a: n, b: n, r: h * 0.095)) }
        if let a = pt(.neck), let b = pt(.root) { out.append(Seg(a: a, b: b, r: h * 0.12)) }
        let limbs: [(Joint, Joint, CGFloat)] = [
            (.neck, .leftShoulder, 0.07), (.neck, .rightShoulder, 0.07),
            (.leftShoulder, .leftElbow, 0.06), (.leftElbow, .leftWrist, 0.06),
            (.rightShoulder, .rightElbow, 0.06), (.rightElbow, .rightWrist, 0.06),
            (.root, .leftHip, 0.07), (.root, .rightHip, 0.07),
            (.leftHip, .leftKnee, 0.065), (.leftKnee, .leftAnkle, 0.06),
            (.rightHip, .rightKnee, 0.065), (.rightKnee, .rightAnkle, 0.06),
        ]
        for (a, b, r) in limbs {
            if upper && (a.isLeg || b.isLeg) { continue }
            if let pa = pt(a), let pb = pt(b) { out.append(Seg(a: pa, b: pb, r: h * r)) }
        }
        return out
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let all = holes.map(\.segs)
        switch phase {
        case .telegraph: return [.wall(holes: all, approach: 0, solid: false)]
        case .live: return [.wall(holes: all, approach: progress, solid: true)]
        case .frozen: return [.wall(holes: all, approach: 1, solid: true)]
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let parts = BodyPart.scored(upperBodyOnly: upper)
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            // Your own hole if you have one, otherwise the nearest.
            let neck = pose[.neck] ?? pose.center
            let own = holes.first(where: { $0.playerID == p.id })
            let hole = own ?? holes.min(by: { hdist($0.neck, neck, aspect) < hdist($1.neck, neck, aspect) })
            let segs = hole?.segs ?? []
            var r = RoundResult()
            r.streakEligible = true
            var inside = 0, counted = 0
            for part in parts {
                let pts = part.joints.compactMap { pose[$0] }
                guard !pts.isEmpty else { continue }  // Hidden points are not scored.
                counted += 1
                let fits = pts.allSatisfy { pt in segs.contains { $0.contains(pt, aspect: aspect, tolerance: 1.2) } }
                if fits {
                    inside += 1
                    r.goodPoints += pts
                } else {
                    r.hitPoints += pts
                }
            }
            r.delta = inside
            if counted >= 4 && inside == counted {
                r.clean = true
                r.bonus = 5
                r.note = "Perfect fit!"
            } else {
                r.note = inside * 2 >= counted ? "Squeezed through!" : "Bonk! Hit the wall!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Strike the \(template.name) pose!"
        case .live: return "HERE IT COMES!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Laser Grid

final class LaserGridMode: GameMode {
    let kind = ModeKind.laserGrid
    private(set) var telegraphDuration = 2.5
    private(set) var liveDuration = 4.0
    var hidesCountdown: Bool { true }

    private enum Motion { case horizontal, vertical, spin }
    private struct Beam { var motion: Motion; var start: CGFloat; var speed: CGFloat; var pivot: CGPoint }
    private var beams: [Beam] = []
    private var lo: CGFloat = 0.1, hi: CGFloat = 0.95
    private var aspect: CGFloat = 16.0 / 9.0
    private var thick: CGFloat = 0.014
    private var margin: CGFloat = 0.02
    private var upper = false

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        let area = ctx.playArea
        lo = area.top
        hi = area.bottom
        thick = 0.014 * ctx.hf
        margin = ctx.unit * 0.03
        telegraphDuration = 2.4 + ctx.settings.tvDelay
        // The snapshot fires at a random moment.
        liveDuration = Double.random(in: 2.0...(3.6 + min(2.0, Double(ctx.round) * 0.3)))
        let count = min(5, 2 + ctx.round / 2)
        let speedUp = 1 + CGFloat(ctx.round) * 0.05
        beams = (0..<count).map { i in
            let sign: CGFloat = Bool.random() ? 1 : -1
            if ctx.round >= 3 && i == 0 {
                return Beam(motion: .spin, start: CGFloat.random(in: 0...(2 * .pi)), speed: CGFloat.random(in: 0.5...0.9) * sign,
                            pivot: CGPoint(x: CGFloat.random(in: 0.35...0.65), y: (lo + hi) / 2))
            }
            if Bool.random() {
                return Beam(motion: .horizontal, start: CGFloat.random(in: lo...hi), speed: CGFloat.random(in: 0.08...0.15) * ctx.hf * speedUp * sign, pivot: .zero)
            }
            return Beam(motion: .vertical, start: CGFloat.random(in: 0.05...0.95), speed: CGFloat.random(in: 0.07...0.13) * ctx.wf * speedUp * sign, pivot: .zero)
        }
    }

    private func seg(_ b: Beam, t: Double) -> Seg {
        let t = CGFloat(t)
        switch b.motion {
        case .horizontal:
            let y = bounce(b.start + b.speed * t, lo, hi)
            return Seg(a: CGPoint(x: -0.05, y: y), b: CGPoint(x: 1.05, y: y), r: thick)
        case .vertical:
            let x = bounce(b.start + b.speed * t, 0.03, 0.97)
            return Seg(a: CGPoint(x: x, y: lo - 0.08), b: CGPoint(x: x, y: hi + 0.08), r: thick)
        case .spin:
            let a = b.start + b.speed * t, len: CGFloat = 2.0
            let dx = cos(a) * len / aspect, dy = sin(a) * len
            return Seg(a: CGPoint(x: b.pivot.x - dx, y: b.pivot.y - dy), b: CGPoint(x: b.pivot.x + dx, y: b.pivot.y + dy), r: thick)
        }
    }

    private var endTime: Double { telegraphDuration + liveDuration }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t: Double
        switch phase {
        case .telegraph: t = progress * telegraphDuration
        case .live: t = telegraphDuration + progress * liveDuration
        case .frozen: t = endTime
        }
        return beams.map { .laser(seg($0, t: t), solid: phase != .telegraph) }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let finals = beams.map { seg($0, t: endTime) }
        let parts = BodyPart.scored(upperBodyOnly: upper)
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            let hit = Judge.partsHit(pose, parts: parts) { pt in finals.contains { $0.distance(to: pt, aspect: aspect) <= $0.r + margin } }
            var r = RoundResult()
            r.streakEligible = true
            r.hitPoints = Judge.points(hit, pose)
            r.delta = -Judge.penalty(hit)
            if hit.isEmpty {
                r.clean = true
                r.bonus = 5
                r.note = "Untouched!"
            } else {
                r.note = hit.contains(.head) ? "Zapped on the head!" : "Zapped!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Lasers warming up..."
        case .live: return "DON'T GET ZAPPED!"
        case .frozen: return "ZAP!"
        }
    }
}

// MARK: - Mirror Me

final class MirrorMeMode: GameMode {
    let kind = ModeKind.mirrorMe
    private(set) var telegraphDuration = 4.0
    private(set) var liveDuration = 2.8

    /// nil = Jom Bot leads (solo play, or the leader isn't in view).
    private var leaderID: Int?
    private var bot = PoseTemplate.all[0]
    /// The pose to copy, in camera-height units (x stretched by aspect).
    private var target: [Joint: CGPoint] = [:]
    /// The same pose fitted into a unit square, for the card on screen.
    private var card: [Joint: CGPoint] = [:]
    private var leaderLatest: Pose?
    private var aspect: CGFloat = 16.0 / 9.0
    private var upper = false

    private static let limbs: [(Joint, Joint)] = [
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist), (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle), (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
    ]

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        let ids = ctx.players.map(\.id)
        leaderID = ids.count >= 2 ? ids[ctx.round % ids.count] : nil
        bot = PoseTemplate.pick(upperBody: upper, round: ctx.round + 2, avoid: bot.name)
        leaderLatest = nil
        target = [:]
        card = [:]
        if leaderID == nil { useBot() }
        telegraphDuration = (leaderID == nil ? 2.6 : 3.8) + ctx.settings.tvDelay
        liveDuration = max(2.0, 3.0 - Double(ctx.round) * 0.1)
    }

    private func useBot() {
        leaderID = nil
        target = bot.points
        card = Self.fit(bot.points)
    }

    private func hu(_ pose: Pose) -> [Joint: CGPoint] {
        var out: [Joint: CGPoint] = [:]
        for (j, p) in pose.points { out[j] = CGPoint(x: p.x * aspect, y: p.y) }
        return out
    }

    /// Fits points into a unit square, centered, keeping their shape.
    private static func fit(_ pts: [Joint: CGPoint]) -> [Joint: CGPoint] {
        let xs = pts.values.map(\.x), ys = pts.values.map(\.y)
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return [:] }
        let w = maxX - minX, h = maxY - minY, s = max(w, h, 0.001)
        var out: [Joint: CGPoint] = [:]
        for (j, p) in pts {
            out[j] = CGPoint(x: (p.x - minX) / s + (s - w) / (2 * s), y: (p.y - minY) / s + (s - h) / (2 * s))
        }
        return out
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard let id = leaderID else { return }
        switch phase {
        case .telegraph:
            if let pose = players.first(where: { $0.id == id })?.pose {
                leaderLatest = pose
                card = Self.fit(hu(pose))
            }
        case .live:
            // The leader's pose locks in when the copying starts.
            if target.isEmpty {
                if let pose = leaderLatest, pose.points.count >= 8 {
                    target = hu(pose)
                    card = Self.fit(target)
                } else {
                    useBot()
                }
            }
        case .frozen:
            break
        }
    }

    /// 0...1: how closely the limb angles match, also trying the mirror image. Nil when too little is visible.
    private func similarity(_ a: [Joint: CGPoint], _ b: [Joint: CGPoint]) -> (score: CGFloat, off: [Joint])? {
        func angle(_ p: [Joint: CGPoint], _ j1: Joint, _ j2: Joint, flip: Bool) -> CGFloat? {
            guard let a = p[j1], let b = p[j2] else { return nil }
            return atan2(b.y - a.y, (b.x - a.x) * (flip ? -1 : 1))
        }
        func swapSide(_ j: Joint) -> Joint {
            let s = j.rawValue
            if s.hasPrefix("left") { return Joint(rawValue: "right" + s.dropFirst(4)) ?? j }
            if s.hasPrefix("right") { return Joint(rawValue: "left" + s.dropFirst(5)) ?? j }
            return j
        }
        let limbs = upper ? Array(Self.limbs.prefix(4)) : Self.limbs
        var best: (CGFloat, [Joint])?
        for flip in [false, true] {
            var diffs: [CGFloat] = [], off: [Joint] = []
            for (j1, j2) in limbs {
                let b1 = flip ? swapSide(j1) : j1, b2 = flip ? swapSide(j2) : j2
                guard let x = angle(a, j1, j2, flip: false), let y = angle(b, b1, b2, flip: flip) else { continue }
                var d = abs(x - y)
                if d > .pi { d = 2 * .pi - d }
                diffs.append(d)
                if d > .pi / 5 { off.append(j2) }
            }
            guard diffs.count >= 2 else { continue }
            let score = max(0, 1 - (diffs.reduce(0, +) / CGFloat(diffs.count)) / (.pi / 2))
            if best == nil || score > best!.0 { best = (score, off) }
        }
        return best.map { (score: $0.0, off: $0.1) }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let color = leaderID ?? -1
        if phase == .telegraph {
            let label = leaderID.map { "P\($0 + 1), strike a pose!" } ?? "Copy Jom Bot!"
            return [.mirrorTarget(points: card, color: color, live: false, label: label)]
        }
        return [.mirrorTarget(points: card, color: color, live: true, label: "Copy this!")]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        var goodCopies = 0
        for p in players where p.id != leaderID {
            guard let pose = poses[p.id] else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            guard let s = similarity(target, hu(pose)) else {
                r.note = "Can't see your arms!"
                out[p.id] = r
                continue
            }
            r.delta = Int((s.score * 6).rounded())
            r.hitPoints = s.off.compactMap { pose[$0] }
            r.goodPoints = pose.points.filter { !s.off.contains($0.key) }.map(\.value)
            if s.score >= 0.85 {
                r.clean = true
                r.bonus = 2
                r.note = "Perfect mirror!"
            } else {
                r.note = s.score >= 0.65 ? "Close copy!" : "Hmm, not quite!"
            }
            if s.score >= 0.7 { goodCopies += 1 }
            out[p.id] = r
        }
        if let id = leaderID {
            var r = RoundResult()
            r.delta = goodCopies
            r.goodPoints = poses[id].map { Array($0.points.values) } ?? []
            r.note = goodCopies > 0 ? "Great pose, leader!" : "Too tricky to copy!"
            out[id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return leaderID.map { "P\($0 + 1) leads!" } ?? "Watch Jom Bot..."
        case .live: return "COPY IT!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Paint Splat

final class PaintSplatMode: GameMode {
    let kind = ModeKind.paintSplat
    private(set) var telegraphDuration = 2.5
    private(set) var liveDuration = 5.0

    private struct Drop { var x: CGFloat; var spawn: Double; var speed: CGFloat; var team: Int; var wobble: Double; var popAt: CGPoint? }
    private var drops: [Drop] = []
    private var radius: CGFloat = 0.05
    private var aspect: CGFloat = 16.0 / 9.0
    private var teamOf: [Int: Int] = [:]
    private var heads: [Int: CGPoint] = [:]
    private var good: [Int: [CGPoint]] = [:]
    private var bad: [Int: [CGPoint]] = [:]
    private var liveT: Double = 0

    static let teamColors = [Color(red: 1.0, green: 0.35, blue: 0.75), Color(red: 0.15, green: 0.7, blue: 1.0)]
    static let teamNames = ["Pink", "Blue"]

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        telegraphDuration = 2.4 + ctx.settings.tvDelay
        liveDuration = 4.5 + min(1.5, Double(ctx.round) * 0.2)
        radius = clamp(ctx.unit * 0.075, 0.035, 0.1)
        teamOf = [:]
        for (i, p) in ctx.players.sorted(by: { $0.id < $1.id }).enumerated() { teamOf[p.id] = i % 2 }
        let solo = ctx.players.count < 2
        let count = min(18, 8 + ctx.round * 2)
        let live = liveDuration
        let speedUp = ctx.hf * (1 + CGFloat(ctx.round) * 0.04)
        drops = []
        for _ in 0..<count {
            let team = solo ? (Double.random(in: 0...1) < 0.6 ? 0 : 1) : Int.random(in: 0...1)
            drops.append(Drop(x: CGFloat.random(in: 0.08...0.92), spawn: Double.random(in: 0...(live - 1.2)),
                              speed: CGFloat.random(in: 0.25...0.4) * speedUp, team: team,
                              wobble: Double.random(in: 0...6), popAt: nil))
        }
        good = [:]
        bad = [:]
        heads = [:]
        liveT = 0
    }

    private func pos(_ d: Drop, _ t: Double) -> CGPoint? {
        guard t >= d.spawn else { return nil }
        let y = -radius + d.speed * CGFloat(t - d.spawn)
        guard y < 1.1 else { return nil }
        return CGPoint(x: d.x + CGFloat(sin(t * 2.5 + d.wobble)) * 0.01, y: y)
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        for p in players { if let h = p.pose?.head { heads[p.id] = h } }
        guard phase == .live else { return }
        liveT = elapsed
        let reach: [Joint] = [.leftWrist, .rightWrist, .leftElbow, .rightElbow, .nose]
        for i in drops.indices where drops[i].popAt == nil {
            guard let c = pos(drops[i], elapsed) else { continue }
            for p in players {
                guard let pose = p.pose else { continue }
                if reach.compactMap({ pose[$0] }).contains(where: { hdist($0, c, aspect) <= radius * 1.3 }) {
                    drops[i].popAt = c
                    if drops[i].team == (teamOf[p.id] ?? 0) {
                        good[p.id, default: []].append(c)
                        SoundFX.shared.good()
                    } else {
                        bad[p.id, default: []].append(c)
                        SoundFX.shared.hit()
                    }
                    break
                }
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        switch phase {
        case .telegraph:
            // Team badges over heads, and the first blobs waiting at the top.
            var out: [DrawItem] = []
            for (id, h) in heads {
                out.append(.blob(center: CGPoint(x: h.x, y: max(0.04, h.y - radius * 2.6)), radius: radius * 0.7,
                                 team: teamOf[id] ?? 0, popped: false, ghost: false))
            }
            for d in drops where d.spawn < 0.8 {
                out.append(.blob(center: CGPoint(x: d.x, y: radius * 1.2), radius: radius, team: d.team, popped: false, ghost: true))
            }
            return out
        case .live, .frozen:
            let t = phase == .frozen ? liveDuration : progress * liveDuration
            var out: [DrawItem] = []
            for d in drops {
                if let p = d.popAt {
                    out.append(.blob(center: p, radius: radius, team: d.team, popped: true, ghost: false))
                } else if let c = pos(d, t) {
                    out.append(.blob(center: c, radius: radius, team: d.team, popped: false, ghost: false))
                }
            }
            return out
        }
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let g = good[p.id] ?? [], b = bad[p.id] ?? []
            r.goodPoints = g
            r.hitPoints = b
            r.delta = g.count * 2 - b.count
            r.streakEligible = true
            if b.isEmpty && g.count >= 3 {
                r.clean = true
                r.bonus = 3
                r.note = "Splat-tastic!"
            } else if g.isEmpty && b.isEmpty {
                r.note = poses[p.id] == nil ? "Not seen" : "No splats!"
            } else {
                r.note = b.isEmpty ? "\(g.count) splats!" : "Oops, wrong color!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return teamOf.count >= 2 ? "Find your team color!" : "Pop the PINK ones!"
        case .live: return "SPLAT!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Hot Potato

final class HotPotatoMode: GameMode {
    let kind = ModeKind.hotPotato
    private(set) var telegraphDuration = 2.5
    private(set) var liveDuration = 5.0
    var hidesCountdown: Bool { true }

    private var bombAt = CGPoint(x: 0.5, y: 0.15)
    private var landed = false
    private var lastTarget: Int?
    private var nextHop: Double = 0
    private var interval: Double = 1.0
    private var radius: CGFloat = 0.1
    private var aspect: CGFloat = 16.0 / 9.0
    private var fuse: Double = 1

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        telegraphDuration = 2.2 + ctx.settings.tvDelay
        liveDuration = Double.random(in: 3.5...(5.0 + min(1.5, Double(ctx.round) * 0.2)))
        interval = max(0.6, 1.1 - Double(ctx.round) * 0.05)
        radius = clamp(ctx.unit * 0.17, 0.06, 0.25)
        bombAt = CGPoint(x: 0.5, y: max(radius + 0.03, ctx.avgHeadY - 0.2 * ctx.hf))
        landed = false
        lastTarget = nil
        nextHop = 0.3
        fuse = 1
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        fuse = max(0, 1 - elapsed / liveDuration)
        // Stop hopping 0.8 s before the end, so whoever is under it has a moment to get out.
        guard elapsed >= nextHop, elapsed < liveDuration - 0.8 else { return }
        let candidates = players.filter { $0.pose?.head != nil }
        guard !candidates.isEmpty else { return }
        let pick = candidates.filter { $0.id != lastTarget }.randomElement() ?? candidates.randomElement()!
        if let h = pick.pose?.head {
            bombAt = h
            landed = true
            lastTarget = pick.id
            SoundFX.shared.tick()
        }
        nextHop = elapsed + interval * Double.random(in: 0.8...1.2)
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        [.bomb(center: bombAt, radius: radius, fuse: phase == .telegraph ? 1 : (phase == .frozen ? 0 : fuse), landed: landed && phase != .telegraph)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            guard let pose = poses[p.id], let head = pose.head else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            var r = RoundResult()
            r.streakEligible = true
            if hdist(head, bombAt, aspect) <= radius * 1.1 {
                r.delta = -3
                r.lostLife = true
                r.hitPoints = BodyPart.head.joints.compactMap { pose[$0] }
                r.note = "BOOM!"
            } else {
                r.delta = 2
                r.clean = true
                r.note = "Phew, safe!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "The fuse is lit..."
        case .live: return "PASS THE POTATO!"
        case .frozen: return "BOOM!"
        }
    }
}

// MARK: - Rubber Band Jump (lompat getah)

final class RubberBandMode: GameMode {
    let kind = ModeKind.rubberBand
    private(set) var telegraphDuration = 2.8
    private(set) var liveDuration = 3.2

    private enum Level {
        case ankle, shin, knee, head, shoulder
        var low: Bool { [.ankle, .shin, .knee].contains(self) }
        /// How far (in body heights) feet must rise, or the nose must drop.
        var need: CGFloat {
            switch self {
            case .ankle: return 0.05
            case .shin: return 0.09
            case .knee: return 0.13
            case .head: return 0.07
            case .shoulder: return 0.14
            }
        }
        var name: String {
            switch self {
            case .ankle: return "ankle"
            case .shin: return "shin"
            case .knee: return "knee"
            case .head: return "head"
            case .shoulder: return "shoulder"
            }
        }
    }

    private struct Ref { let foot: CGFloat; let nose: CGFloat; let h: CGFloat }
    private enum Status { case waiting, cleared, caught }
    private var level = Level.ankle
    private var refs: [Int: Ref] = [:]
    private var status: [Int: Status] = [:]
    private var caughtAt: [Int: [CGPoint]] = [:]
    private var bandY: CGFloat = 0.85
    private var leftToRight = true
    private var delay: Double = 0
    private var knotX: CGFloat = 0
    private var aspect: CGFloat = 16.0 / 9.0

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        let seq: [Level] = ctx.upperBody ? [.head, .head, .shoulder, .head, .shoulder] : [.ankle, .head, .shin, .shoulder, .knee, .head]
        level = seq[ctx.round % seq.count]
        delay = ctx.settings.tabletop ? 0 : ctx.settings.tvDelay
        telegraphDuration = 2.6 + delay
        liveDuration = max(2.2, 3.2 - Double(ctx.round) * 0.08) + delay
        leftToRight = ctx.round % 2 == 0
        refs = [:]
        status = [:]
        caughtAt = [:]
        knotX = leftToRight ? 0 : 1
        var ys: [CGFloat] = []
        for p in ctx.players {
            guard let pose = p.pose else { continue }
            let h = Judge.bodyHeight(pose, aspect: aspect, fallback: ctx.unit)
            let foot = pose.footY ?? min(0.98, (pose.head?.y ?? 0.3) + h * 0.95)
            let nose = pose.head?.y ?? 0.3
            refs[p.id] = Ref(foot: foot, nose: nose, h: h)
            status[p.id] = .waiting
            ys.append(level.low ? foot - h * level.need * 1.4 : nose + h * level.need - h * 0.03)
        }
        bandY = ys.isEmpty ? (level.low ? 0.85 : 0.3) : ys.reduce(0, +) / CGFloat(ys.count)
    }

    private func clears(_ pose: Pose, _ ref: Ref) -> Bool {
        if level.low {
            let ankles = [pose[.leftAnkle], pose[.rightAnkle]].compactMap { $0 }
            guard let lowest = ankles.map(\.y).max() else { return false }
            return lowest < ref.foot - ref.h * level.need
        }
        guard let nose = pose.head?.y else { return false }
        return nose > ref.nose + ref.h * level.need
    }

    private func knot(at t: Double) -> CGFloat {
        let span = max(0.1, liveDuration - delay)
        let x = CGFloat(min(1.1, max(-0.1, t / span * 1.2 - 0.1)))
        return leftToRight ? x : 1 - x
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        knotX = knot(at: elapsed)
        // Judge against where the knot was on the TV a moment ago.
        let seen = knot(at: elapsed - delay)
        for p in players {
            guard status[p.id] == .waiting, let pose = p.pose, let ref = refs[p.id] else { continue }
            let window = 0.07 / aspect + pose.bounds.width / 2
            let d = (seen - pose.center.x) * (leftToRight ? 1 : -1)
            if abs(d) <= window {
                if clears(pose, ref) {
                    status[p.id] = .cleared
                    SoundFX.shared.good()
                }
            } else if d > window {
                status[p.id] = .caught
                caughtAt[p.id] = level.low ? [pose[.leftAnkle], pose[.rightAnkle]].compactMap { $0 } : BodyPart.head.joints.compactMap { pose[$0] }
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let x: CGFloat = phase == .telegraph ? (leftToRight ? 0 : 1) : (phase == .frozen ? (leftToRight ? 1.1 : -0.1) : knotX)
        return [.band(y: bandY, knotX: x, low: level.low, solid: phase != .telegraph)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            r.streakEligible = true
            var s = status[p.id] ?? .waiting
            if s == .waiting, let pose = poses[p.id], let ref = refs[p.id] { s = clears(pose, ref) ? .cleared : .caught }
            switch s {
            case .cleared:
                r.delta = 1
                r.bonus = 2
                r.clean = true
                r.goodPoints = poses[p.id].map { Array($0.points.values) } ?? []
                r.note = level.low ? "Over it!" : "Under it!"
            case .caught, .waiting:
                if refs[p.id] == nil && poses[p.id] == nil {
                    r.note = "Not seen"
                    r.streakEligible = false
                } else {
                    r.delta = -2
                    r.hitPoints = caughtAt[p.id] ?? []
                    r.note = "Caught by the band!"
                }
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return level.low ? "\(level.name.capitalized) high: get ready to JUMP!" : "\(level.name.capitalized) high: get ready to DUCK!"
        case .live: return level.low ? "JUMP!" : "DUCK!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Team Shape

final class TeamShapeMode: GameMode {
    let kind = ModeKind.teamShape
    private(set) var telegraphDuration = 3.5
    private(set) var liveDuration = 3.5
    var needsOutlines: Bool { true }

    private struct LetterShape { let name: String; let strokes: [[CGPoint]] }
    private static let shapes: [LetterShape] = {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        let circle = (0...24).map { i -> CGPoint in
            let a = CGFloat(i) / 24 * 2 * .pi
            return p(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5)
        }
        return [
            LetterShape(name: "T", strokes: [[p(0, 0), p(1, 0)], [p(0.5, 0), p(0.5, 1)]]),
            LetterShape(name: "Y", strokes: [[p(0, 0), p(0.5, 0.45)], [p(1, 0), p(0.5, 0.45)], [p(0.5, 0.45), p(0.5, 1)]]),
            LetterShape(name: "X", strokes: [[p(0, 0), p(1, 1)], [p(1, 0), p(0, 1)]]),
            LetterShape(name: "V", strokes: [[p(0, 0), p(0.5, 1)], [p(1, 0), p(0.5, 1)]]),
            LetterShape(name: "L", strokes: [[p(0, 0), p(0, 1)], [p(0, 1), p(1, 1)]]),
            LetterShape(name: "H", strokes: [[p(0, 0), p(0, 1)], [p(1, 0), p(1, 1)], [p(0, 0.5), p(1, 0.5)]]),
            LetterShape(name: "O", strokes: [circle]),
        ]
    }()

    private var shape = TeamShapeMode.shapes[0]
    private var dots: [CGPoint] = []
    private var covered: [Bool] = []
    private var dotR: CGFloat = 0.03
    private var aspect: CGFloat = 16.0 / 9.0
    private var judged = false

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        judged = false
        let n = max(1, ctx.poses.count)
        // Solo players get shapes one body can make.
        let pool = n == 1 ? Self.shapes.filter { ["T", "Y", "X", "V"].contains($0.name) } : Self.shapes
        shape = pool.filter { $0.name != shape.name }.randomElement() ?? pool[0]
        telegraphDuration = 3.2 + ctx.settings.tvDelay
        liveDuration = 3.5
        let u = ctx.unit
        let wHU = u * (0.55 + 0.45 * CGFloat(n - 1)), hHU = u * (ctx.upperBody ? 0.5 : 0.85)
        let xs = ctx.poses.map(\.center.x)
        let cx = xs.isEmpty ? 0.5 : xs.reduce(0, +) / CGFloat(xs.count)
        let cy = ctx.upperBody ? ctx.avgHeadY + hHU * 0.35 : (ctx.avgHeadY + ctx.avgFootY) / 2
        let w = min(0.9, wHU / aspect), h = min(0.9, hHU)
        let origin = CGPoint(x: clamp(cx - w / 2, 0.05, 0.95 - w), y: clamp(cy - h / 2, 0.04, 0.96 - h))
        dotR = clamp(u * 0.045, 0.015, 0.06)
        let spacing = dotR * 2.6
        dots = []
        for stroke in shape.strokes {
            for i in 0..<(stroke.count - 1) {
                let a = CGPoint(x: origin.x + stroke[i].x * w, y: origin.y + stroke[i].y * h)
                let b = CGPoint(x: origin.x + stroke[i + 1].x * w, y: origin.y + stroke[i + 1].y * h)
                let steps = max(1, Int((hdist(a, b, aspect) / spacing).rounded()))
                for k in 0...steps {
                    let t = CGFloat(k) / CGFloat(steps)
                    let q = CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                    if !dots.contains(where: { hdist($0, q, aspect) < spacing * 0.6 }) { dots.append(q) }
                }
            }
        }
        covered = Array(repeating: false, count: dots.count)
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        [.shapeTarget(dots: dots, covered: judged ? covered : Array(repeating: false, count: dots.count),
                      radius: dotR, solid: phase != .telegraph, label: "Make a \(shape.name)!")]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let joints = poses.values.flatMap { $0.points.values }
        let outline = outlines.values.flatMap { $0 }
        for (i, d) in dots.enumerated() {
            covered[i] = joints.contains { hdist($0, d, aspect) <= dotR * 2.2 } || outline.contains { hdist($0, d, aspect) <= dotR }
        }
        judged = true
        let frac = dots.isEmpty ? 0 : Double(covered.filter { $0 }.count) / Double(dots.count)
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            guard poses[p.id] != nil else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            r.streakEligible = true
            r.delta = Int((frac * 10).rounded())
            r.note = "\(Int(frac * 100))% filled"
            if frac >= 0.85 {
                r.clean = true
                r.bonus = 3
                r.note = "Shape nailed!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Make a \(shape.name) together!"
        case .live: return "HOLD THE SHAPE!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Rhythm Dodge

final class RhythmDodgeMode: GameMode {
    let kind = ModeKind.rhythmDodge
    private(set) var telegraphDuration = 2.4
    private(set) var liveDuration = 5.0
    var hidesCountdown: Bool { true }

    private let beatsPerRound = 8
    private var beat: Double = 0.6
    private var delay: Double = 0
    private var lanes: [CGRect] = []
    /// For each beat (1...8), the lanes that slam.
    private var pattern: [[Int]] = []
    private var lastSound = -1
    private var judgedBeats = 0
    private var clean: [Int: Int] = [:]
    private var misses: [Int: Int] = [:]
    private var combo: [Int: Int] = [:]
    private var hitAt: [Int: [CGPoint]] = [:]
    private var upper = false

    func startRound(_ ctx: RoundContext) {
        upper = ctx.upperBody
        let bpm = min(140, 96 + Double(ctx.round) * 6)
        beat = 60 / bpm
        delay = ctx.settings.tabletop ? 0 : ctx.settings.tvDelay
        telegraphDuration = beat * 4
        liveDuration = beat * Double(beatsPerRound) + delay + 0.25
        let (top, bottom) = ctx.playArea
        let n = ctx.players.count >= 3 ? 4 : 3
        let w = 0.94 / CGFloat(n)
        lanes = (0..<n).map { CGRect(x: 0.03 + CGFloat($0) * w, y: top, width: w, height: bottom - top) }
        pattern = (0..<beatsPerRound).map { _ in
            let first = Int.random(in: 0..<n)
            if ctx.round >= 2 && Double.random(in: 0...1) < 0.35 {
                let second = (first + Int.random(in: 1..<n)) % n
                return [first, second]
            }
            return [first]
        }
        lastSound = -1
        judgedBeats = 0
        clean = [:]
        misses = [:]
        combo = [:]
        hitAt = [:]
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        switch phase {
        case .telegraph:
            // Count-in: 1, 2, 3, 4.
            let k = Int(elapsed / beat)
            if k != lastSound && k < 4 {
                lastSound = k
                SoundFX.shared.beat(accent: k == 0)
            }
        case .live:
            let k = Int(elapsed / beat)
            if k != lastSound + 4 && k >= 1 && k <= beatsPerRound {
                lastSound = k - 4
                SoundFX.shared.beat(accent: (k - 1) % 4 == 0)
            }
            // Judge each landing when players see it land on the TV.
            while judgedBeats < beatsPerRound && elapsed >= Double(judgedBeats + 1) * beat + delay {
                let zones = pattern[judgedBeats].map { lanes[$0].insetBy(dx: 0.01, dy: 0) }
                let parts = BodyPart.scored(upperBodyOnly: upper)
                for p in players {
                    guard let pose = p.pose else { continue }
                    let hit = Judge.partsHit(pose, parts: parts) { pt in zones.contains { $0.contains(pt) } }
                    if hit.isEmpty {
                        clean[p.id, default: 0] += 1
                        combo[p.id, default: 0] += 1
                    } else {
                        misses[p.id, default: 0] += 1
                        combo[p.id] = 0
                        hitAt[p.id] = Judge.points(hit, pose)
                    }
                }
                judgedBeats += 1
            }
        case .frozen:
            break
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        if phase == .telegraph {
            // Show the first beat's warning during the count-in.
            var first: [DrawItem] = []
            for l in pattern.first ?? [] {
                first.append(.slam(lanes[l], warn: true, alpha: 0.25 + 0.5 * progress, hue: 0))
            }
            return first
        }
        let t = phase == .frozen ? Double(beatsPerRound) * beat : progress * liveDuration
        var out: [DrawItem] = []
        for (i, lanesNow) in pattern.enumerated() {
            let land = Double(i + 1) * beat
            for l in lanesNow {
                if t >= land - beat && t < land {
                    out.append(.slam(lanes[l], warn: true, alpha: 0.3 + 0.6 * (t - (land - beat)) / beat, hue: i % 3))
                } else if t >= land && t <= land + beat * 0.45 {
                    out.append(.slam(lanes[l], warn: false, alpha: 1, hue: i % 3))
                }
            }
        }
        let best = combo.values.max() ?? 0
        out.append(.beatMeter(beat: min(beatsPerRound, Int(t / beat)), total: beatsPerRound, combo: best))
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let c = clean[p.id] ?? 0, m = misses[p.id] ?? 0
            guard c + m > 0 else {
                out[p.id] = RoundResult(note: "Not seen")
                continue
            }
            r.streakEligible = true
            r.delta = c
            r.hitPoints = hitAt[p.id] ?? []
            if m == 0 {
                r.clean = true
                r.bonus = 5
                r.note = "Full combo!"
            } else {
                r.note = "\(c)/\(c + m) beats"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "1, 2, 3, 4..."
        case .live: return "DODGE THE BEAT!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Boss Battle

final class BossBattleMode: GameMode {
    let kind = ModeKind.bossBattle
    private(set) var telegraphDuration = 2.8
    private(set) var liveDuration = 4.0

    private struct WeakSpot { var center: CGPoint; var hitBy: Int? }
    private var hp: Double = 10
    private var maxHP: Double = 10
    private var level = 0
    private var bossAt = CGPoint(x: 0.5, y: 0.15)
    private var bossSize: CGFloat = 0.25
    private var spots: [WeakSpot] = []
    private var weakR: CGFloat = 0.04
    private var zones: [CGRect] = []
    private var hurtUntil: Double = 0
    private var liveT: Double = 0
    private var aspect: CGFloat = 16.0 / 9.0
    private var upper = false
    private var defeatedThisRound = false

    func startRound(_ ctx: RoundContext) {
        aspect = ctx.aspect
        upper = ctx.upperBody
        defeatedThisRound = false
        if ctx.round == 0 {
            maxHP = Double(max(1, ctx.players.count)) * 2.0 * Double(max(3, ctx.roundsInMode)) * 0.6
            hp = maxHP
            level = 0
        }
        telegraphDuration = 2.6 + ctx.settings.tvDelay
        liveDuration = max(3.0, 4.0 - Double(ctx.round) * 0.1)
        let u = ctx.unit
        let (top, bottom) = ctx.playArea
        bossSize = clamp(u * 0.42, 0.12, 0.32)
        bossAt = CGPoint(x: 0.5, y: max(bossSize / 2 + 0.02, top - bossSize * 0.2))
        weakR = clamp(u * 0.06, 0.025, 0.07)
        // Weak points within arm's reach of each player.
        spots = []
        let poses = ctx.poses
        let count = 2 + min(2, max(0, poses.count - 1)) + ctx.round / 3
        for i in 0..<count {
            let anchor = poses.isEmpty ? nil : poses[i % poses.count]
            let base = anchor?.shoulderMid ?? CGPoint(x: CGFloat.random(in: 0.25...0.75), y: (top + bottom) / 2)
            let a = CGFloat.random(in: (.pi * 1.1)...(.pi * 1.9))  // Upward half circle.
            let d = u * CGFloat.random(in: 0.3...0.45)
            spots.append(WeakSpot(center: CGPoint(x: clamp(base.x + cos(a) * d / aspect, 0.06, 0.94), y: clamp(base.y + sin(a) * d, top, bottom - 0.05)), hitBy: nil))
        }
        // Slam zones: columns, leaving room to dodge.
        let n = min(3, 1 + ctx.round / 2)
        let w = clamp(u * 0.35 / aspect, 0.1, 0.28)
        zones = []
        for _ in 0..<n {
            for _ in 0..<10 {
                let r = CGRect(x: CGFloat.random(in: 0.02...(0.98 - w)), y: top, width: w, height: bottom - top)
                if !zones.contains(where: { $0.insetBy(dx: -0.03, dy: 0).intersects(r) }) {
                    zones.append(r)
                    break
                }
            }
        }
        hurtUntil = 0
        liveT = 0
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        guard phase == .live else { return }
        liveT = elapsed
        let fists: [Joint] = [.leftWrist, .rightWrist, .leftElbow, .rightElbow]
        for i in spots.indices where spots[i].hitBy == nil {
            for p in players {
                guard let pose = p.pose else { continue }
                if fists.compactMap({ pose[$0] }).contains(where: { hdist($0, spots[i].center, aspect) <= weakR * 1.4 }) {
                    spots[i].hitBy = p.id
                    hp = max(0, hp - 1)
                    hurtUntil = elapsed + 0.4
                    SoundFX.shared.good()
                    break
                }
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        var out: [DrawItem] = [.boss(center: bossAt, size: bossSize, hp: maxHP > 0 ? hp / maxHP : 0, level: level,
                                     hurt: phase == .live && liveT < hurtUntil)]
        for w in spots {
            out.append(.weakPoint(center: w.center, radius: weakR, hit: w.hitBy != nil, solid: phase != .telegraph))
        }
        for z in zones {
            switch phase {
            case .telegraph: out.append(.slam(z, warn: true, alpha: 0.25 + 0.3 * progress, hue: 0))
            case .live: out.append(.slam(z, warn: true, alpha: 0.4 + 0.5 * progress, hue: 0))
            case .frozen: out.append(.slam(z, warn: false, alpha: 1, hue: 0))
            }
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let parts = BodyPart.scored(upperBodyOnly: upper)
        let beaten = hp <= 0
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let hits = spots.filter { $0.hitBy == p.id }
            r.goodPoints = hits.map(\.center)
            guard let pose = poses[p.id] else {
                r.delta = hits.count * 2
                r.note = "Not seen"
                out[p.id] = r
                continue
            }
            let bonk = Judge.partsHit(pose, parts: parts) { pt in zones.contains { $0.contains(pt) } }
            r.streakEligible = true
            r.hitPoints = Judge.points(bonk, pose)
            r.delta = hits.count * 2 - Judge.penalty(bonk)
            r.clean = bonk.isEmpty
            if beaten {
                r.bonus = 5
                r.note = "Boss down!"
            } else if !bonk.isEmpty {
                r.note = "Slammed!"
            } else {
                r.note = hits.isEmpty ? "Dodged!" : "Pow! x\(hits.count)"
            }
            out[p.id] = r
        }
        if beaten && !defeatedThisRound {
            // A tougher boss steps in.
            defeatedThisRound = true
            level += 1
            maxHP *= 1.4
            hp = maxHP
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return level == 0 ? "The boss is charging up!" : "Boss level \(level + 1)!"
        case .live: return "PUNCH THE WEAK SPOTS!"
        case .frozen: return "SLAM!"
        }
    }
}
