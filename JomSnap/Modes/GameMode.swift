import SwiftUI

enum ModeKind: String, CaseIterable, Identifiable {
    case boxDodge, holeInWall, statueTag, funnyFaces
    case laserGrid, mirrorMe, paintSplat, hotPotato, rubberBand
    case teamShape, rhythmDodge, bossBattle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .boxDodge: return "Dodge & Grab"
        case .holeInWall: return "Hole in the Wall"
        case .statueTag: return "Statue Tag"
        case .funnyFaces: return "Funny Faces"
        case .laserGrid: return "Laser Grid"
        case .mirrorMe: return "Mirror Me"
        case .paintSplat: return "Paint Splat"
        case .hotPotato: return "Hot Potato"
        case .rubberBand: return "Rubber Band Jump"
        case .teamShape: return "Team Shape"
        case .rhythmDodge: return "Rhythm Dodge"
        case .bossBattle: return "Boss Battle"
        }
    }

    var howTo: String {
        switch self {
        case .boxDodge: return "Dodge the box buddies, grab the stars!"
        case .holeInWall: return "A wall is coming! Make your body fit the hole."
        case .statueTag: return "Dance on green. FREEZE on red!"
        case .funnyFaces: return "Copy the silly face before the snap!"
        case .laserGrid: return "Duck and weave between the lasers. The snap can come any time!"
        case .mirrorMe: return "One player strikes a pose. Everyone else copies it!"
        case .paintSplat: return "Pop the blobs in your team's color. Stay away from the others!"
        case .hotPotato: return "The bomb hops onto heads. Don't be under it when it blows!"
        case .rubberBand: return "Jump over the low band, duck under the high one!"
        case .teamShape: return "Work together to fill the shape with your bodies!"
        case .rhythmDodge: return "Blocks slam down on the beat. Dodge every one!"
        case .bossBattle: return "Punch the boss's weak spots, dodge its slams!"
        }
    }

    var scoring: String {
        switch self {
        case .boxDodge: return "Bonk −1 to −3 · Star +3 · Clean round +5"
        case .holeInWall: return "+1 per body part in the hole · Perfect fit +5"
        case .statueTag: return "Freeze +3 · Dance on green +1"
        case .funnyFaces: return "Match +5 · Nice try +1"
        case .laserGrid: return "Zapped −1 to −3 · Clean round +5"
        case .mirrorMe: return "Up to +6 for a close copy · Leader +1 per good copy"
        case .paintSplat: return "Your color +2 · Wrong color −1"
        case .hotPotato: return "Safe +2 · Boom −3"
        case .rubberBand: return "Cleared +3 · Caught −2"
        case .teamShape: return "Up to +10 each for filling the shape"
        case .rhythmDodge: return "+1 per clean beat · Full combo +5"
        case .bossBattle: return "Weak spot +2 · Slammed −1 to −3 · Boss down +5"
        }
    }

    /// Tile picture: a Kenney 3D model (CC0) rendered to a large transparent PNG.
    var art: String {
        switch self {
        case .boxDodge: return "TileDodge"
        case .holeInWall: return "TileWall"
        case .statueTag: return "TileStatue"
        case .funnyFaces: return "TileFaces"
        case .laserGrid: return "TileLaser"
        case .mirrorMe: return "TileMirror"
        case .paintSplat: return "TilePaint"
        case .hotPotato: return "TilePotato"
        case .rubberBand: return "TileBand"
        case .teamShape: return "TileTeam"
        case .rhythmDodge: return "TileRhythm"
        case .bossBattle: return "TileBoss"
        }
    }

    var symbol: String {
        switch self {
        case .boxDodge: return "star.fill"
        case .holeInWall: return "rectangle.portrait.inset.filled"
        case .statueTag: return "light.beacon.max.fill"
        case .funnyFaces: return "face.smiling.inverse"
        case .laserGrid: return "line.3.crossed.swirl.circle.fill"
        case .mirrorMe: return "figure.2.arms.open"
        case .paintSplat: return "paintpalette.fill"
        case .hotPotato: return "flame.fill"
        case .rubberBand: return "figure.jumprope"
        case .teamShape: return "person.3.fill"
        case .rhythmDodge: return "music.note"
        case .bossBattle: return "bolt.shield.fill"
        }
    }

    var colors: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        switch self {
        case .boxDodge: return [c(1.0, 0.36, 0.48), c(1.0, 0.6, 0.15)]
        case .holeInWall: return [c(0.95, 0.5, 0.3), c(0.7, 0.28, 0.2)]
        case .statueTag: return [c(0.1, 0.85, 0.75), c(0.2, 0.45, 1.0)]
        case .funnyFaces: return [c(1.0, 0.78, 0.1), c(0.75, 0.3, 1.0)]
        case .laserGrid: return [c(1.0, 0.2, 0.45), c(0.35, 0.1, 0.6)]
        case .mirrorMe: return [c(0.4, 0.8, 1.0), c(0.55, 0.35, 1.0)]
        case .paintSplat: return [c(1.0, 0.4, 0.75), c(0.2, 0.7, 1.0)]
        case .hotPotato: return [c(1.0, 0.65, 0.1), c(0.95, 0.25, 0.2)]
        case .rubberBand: return [c(0.5, 0.95, 0.3), c(0.1, 0.65, 0.5)]
        case .teamShape: return [c(0.3, 0.9, 0.85), c(0.2, 0.5, 0.95)]
        case .rhythmDodge: return [c(0.85, 0.35, 1.0), c(1.0, 0.35, 0.6)]
        case .bossBattle: return [c(0.45, 0.3, 0.85), c(0.15, 0.1, 0.35)]
        }
    }

    /// Fewest players the mode needs to be fun. Below this it still runs, with a computer stand-in where needed.
    var minPlayers: Int {
        switch self {
        case .mirrorMe, .paintSplat: return 2
        default: return 1
        }
    }

    func make() -> GameMode {
        switch self {
        case .boxDodge: return BoxDodgeMode()
        case .holeInWall: return HoleInWallMode()
        case .statueTag: return StatueTagMode()
        case .funnyFaces: return FunnyFacesMode()
        case .laserGrid: return LaserGridMode()
        case .mirrorMe: return MirrorMeMode()
        case .paintSplat: return PaintSplatMode()
        case .hotPotato: return HotPotatoMode()
        case .rubberBand: return RubberBandMode()
        case .teamShape: return TeamShapeMode()
        case .rhythmDodge: return RhythmDodgeMode()
        case .bossBattle: return BossBattleMode()
        }
    }
}

/// One tile on the game menu.
enum MenuTile: Hashable {
    case mode(ModeKind)
    case party
}

/// The game picker in pages: one row of 5 across the top of the screen (landscape), or 2 × 2 (portrait),
/// so players stay visible below it. The left and right arrows move between pages and wrap around.
enum MenuPages {
    static let all: [MenuTile] = [.mode(.boxDodge), .mode(.holeInWall), .mode(.statueTag), .mode(.funnyFaces), .party,
                                  .mode(.laserGrid), .mode(.mirrorMe), .mode(.paintSplat), .mode(.hotPotato), .mode(.rubberBand),
                                  .mode(.teamShape), .mode(.rhythmDodge), .mode(.bossBattle)]

    static func perPage(portrait: Bool) -> Int { portrait ? 4 : 5 }

    static func pageCount(_ total: Int, portrait: Bool) -> Int {
        max(1, (total + perPage(portrait: portrait) - 1) / perPage(portrait: portrait))
    }

    /// The indexes (into a list of `total` items) shown on one page.
    static func range(_ page: Int, total: Int, portrait: Bool) -> Range<Int> {
        let n = perPage(portrait: portrait)
        let p = max(0, min(pageCount(total, portrait: portrait) - 1, page))
        return (p * n)..<min(total, p * n + n)
    }

    static func tiles(_ page: Int, portrait: Bool) -> [MenuTile] {
        Array(all[range(page, total: all.count, portrait: portrait)])
    }
}

/// Where the staging screen's tiles and arrows sit, in normalized screen coordinates (0...1 of the screen
/// the players watch). Kelvin wants the picker along the top, so the players stay in view underneath.
enum MenuLayout {
    static func rect(_ i: Int, count: Int, portrait: Bool = false) -> CGRect {
        let cols = portrait ? 2 : 5
        let rows = portrait ? 2 : 1
        let left: CGFloat = portrait ? 0.17 : 0.12, right: CGFloat = 1 - left
        let top: CGFloat = portrait ? 0.1 : 0.13, bottom: CGFloat = portrait ? 0.4 : 0.42
        let gapX: CGFloat = portrait ? 0.03 : 0.015, gapY: CGFloat = 0.015
        let w = (right - left - gapX * CGFloat(cols - 1)) / CGFloat(cols)
        let h = (bottom - top - gapY * CGFloat(rows - 1)) / CGFloat(rows)
        // A short last page stays centered.
        let inRow = portrait ? min(cols, count - (i / cols) * cols) : count
        let shift = CGFloat(cols - max(1, min(cols, inRow))) * (w + gapX) / 2
        let row = i / cols, col = i % cols
        return CGRect(x: left + shift + CGFloat(col) * (w + gapX), y: top + CGFloat(row) * (h + gapY), width: w, height: h)
    }

    static func tileIndex(at p: CGPoint, count: Int, portrait: Bool = false) -> Int? {
        (0..<count).first { rect($0, count: count, portrait: portrait).contains(p) }
    }

    /// The left (-1) or right (1) arrow, level with the tiles. A bit larger than it looks, so it's easy to hit.
    static func arrowRect(_ d: Int, portrait: Bool = false) -> CGRect {
        let w: CGFloat = portrait ? 0.16 : 0.11, h: CGFloat = portrait ? 0.14 : 0.26
        let cy: CGFloat = portrait ? 0.25 : 0.275
        let x: CGFloat = d < 0 ? 0.0 : 1 - w
        return CGRect(x: x, y: cy - h / 2, width: w, height: h)
    }
}

/// Where "Let's play!" sits on "Who's playing?": one big tile at the top middle, where the game tiles go
/// later, so any player can reach it with a raised hand (normalized screen coordinates, like MenuLayout).
enum IdentifyLayout {
    static func goRect(portrait: Bool = false) -> CGRect {
        portrait ? CGRect(x: 0.22, y: 0.1, width: 0.56, height: 0.19)
                 : CGRect(x: 0.37, y: 0.13, width: 0.26, height: 0.29)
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
    /// Width / height of the camera image: about 1.78 in landscape, 0.56 in portrait.
    var aspect: CGFloat = 16.0 / 9.0

    var poses: [Pose] { players.compactMap(\.pose) }

    /// Tabletop or small-room play: only head, torso and arms are scored.
    var upperBody: Bool { settings.upperBodyOnly || settings.tabletop }

    /// Size correction for shapes designed on a 16:9 landscape frame, so they keep their on-screen size
    /// in portrait. Multiply normalized widths by `wf` and heights by `hf`.
    var wf: CGFloat { sqrt((16.0 / 9.0) / max(0.2, aspect)) }
    var hf: CGFloat { sqrt(max(0.2, aspect) / (16.0 / 9.0)) }

    /// Rough body size in camera-height units (shoulder width × 4.2), for sizing shapes to the players.
    var unit: CGFloat {
        let ws = poses.compactMap { p -> CGFloat? in
            guard let l = p[.leftShoulder], let r = p[.rightShoulder] else { return nil }
            return hypot((l.x - r.x) * aspect, l.y - r.y)
        }
        let fallback: CGFloat = (settings.tabletop ? 0.9 : 0.6) * hf
        guard !ws.isEmpty else { return fallback }
        return clamp(ws.reduce(0, +) / CGFloat(ws.count) * 4.2, 0.25, 1.6)
    }

    /// Converts a horizontal distance in camera-height units to a normalized x distance.
    func dx(_ hu: CGFloat) -> CGFloat { hu / max(0.2, aspect) }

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
    var needsFaces: Bool { get }
    func setFaces(_ faces: [Int: VisionJobs.FaceReading])
    func startRound(_ ctx: RoundContext)
    func tick(phase: RoundPhase, elapsed: Double, players: [Player])
    func items(phase: RoundPhase, progress: Double) -> [DrawItem]
    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult]
    func banner(phase: RoundPhase) -> String
    /// True when the snapshot time is a surprise (no countdown on screen).
    var hidesCountdown: Bool { get }
    /// Keep the middle of the screen clear while playing (see GameScreenView.quietLive).
    var quietLiveHUD: Bool { get }
}

extension GameMode {
    var hidesCountdown: Bool { false }
    var quietLiveHUD: Bool { false }
    var needsOutlines: Bool { false }
    var needsFaces: Bool { false }
    func setFaces(_ faces: [Int: VisionJobs.FaceReading]) {}
    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {}
}

func clamp(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(hi, max(lo, v)) }

// MARK: - Stages

enum BoxTheme: String, Codable {
    case jelly, fruit, gift, robot, monster
}

struct BoxLook {
    let theme: BoxTheme
    let variant: Int
}

enum BoxStage: Int, CaseIterable, Identifiable {
    case jellyPark, bubbleGarden, fruitStall, nightMarket, giftFactory, toyTown, robotLab, spaceStation, monsterIsland, thunderCastle

    var id: Int { rawValue }
    var number: Int { rawValue + 1 }

    var title: String {
        ["Jelly Park", "Bubble Garden", "Fruit Stall", "Night Market", "Gift Factory",
         "Toy Town", "Robot Lab", "Space Station", "Monster Island", "Thunder Castle"][rawValue]
    }

    var theme: BoxTheme { [BoxTheme.jelly, .fruit, .gift, .robot, .monster][rawValue / 2] }

    var colors: [Color] {
        let c: [(Double, Double, Double, Double, Double, Double)] = [
            (1.0, 0.55, 0.75, 0.6, 0.45, 1.0), (0.45, 0.9, 1.0, 0.35, 0.65, 1.0),
            (0.6, 0.85, 0.2, 0.95, 0.6, 0.1), (1.0, 0.55, 0.25, 0.48, 0.24, 0.72),
            (1.0, 0.35, 0.35, 0.25, 0.5, 1.0), (1.0, 0.76, 0.2, 1.0, 0.36, 0.62),
            (0.3, 0.85, 1.0, 0.25, 0.31, 0.65), (0.35, 0.25, 0.8, 0.08, 0.06, 0.25),
            (0.35, 0.85, 0.55, 0.18, 0.55, 0.35), (0.48, 0.36, 1.0, 0.17, 0.12, 0.35),
        ]
        let v = c[rawValue]
        return [Color(red: v.0, green: v.1, blue: v.2), Color(red: v.3, green: v.4, blue: v.5)]
    }

    /// Box buddies on screen in a round (0-based). Never fewer than 3 (Kelvin, 2026-12-10).
    func boxCount(round r: Int) -> Int {
        let base = [3, 3, 3, 3, 4, 4, 4, 4, 5, 5][rawValue]
        let cap = [4, 4, 5, 5, 5, 6, 6, 6, 7, 7][rawValue]
        return min(base + r / 2, cap)
    }

    /// How many of a round's boxes move; the rest sit still. About a third sit still (at least one), except
    /// for a gentle start with a single mover in the first two rounds of the first three stages.
    func movingCount(round r: Int, of total: Int) -> Int {
        if r < 2 && rawValue < 3 { return 1 }
        return max(1, total - max(1, (total + 1) / 3))
    }

    /// Stars to grab from round 3 on.
    var goodies: Int { [1, 2, 2, 2, 2, 3, 3, 3, 3, 4][rawValue] }

    var speed: ClosedRange<CGFloat> {
        let lo = 0.06 + CGFloat(rawValue) * 0.01
        return lo...(lo + 0.04)
    }

    /// From stage 5, boxes can fly diagonally from the first round.
    var diagonal: Bool { rawValue >= 4 }
    /// The round from which moving boxes change direction mid-round (0-based): round 5, or round 4 from stage 7.
    var turnsFromRound: Int { rawValue >= 6 ? 3 : 4 }
    /// From stage 6, stars drift too.
    var driftingStars: Bool { rawValue >= 5 }
}

// MARK: - Dodge & Grab

final class BoxDodgeMode: GameMode {
    let kind = ModeKind.boxDodge
    private(set) var telegraphDuration = 2.6
    private(set) var liveDuration = 4.0
    var needsOutlines: Bool { true }
    var quietLiveHUD: Bool { true }
    private(set) var stage: BoxStage = .jellyPark

    /// A box buddy. Still ones have no legs and keep their spot all round. Moving ones bounce around the play
    /// area; each leg is a velocity that starts at `at` seconds into the round, so in later rounds a box can
    /// turn or reverse mid-round. Positions are a pure function of time, so the snapshot judges exactly what
    /// was drawn.
    private struct MovingBox { var origin: CGRect; var legs: [Leg]; var look: BoxLook }
    private struct Leg { var at: Double; var vx: CGFloat; var vy: CGFloat }
    private enum Path: CaseIterable { case across, upDown, diagonal }
    private struct Goodie { var origin: CGPoint; var radius: CGFloat; var vx: CGFloat; var phase: Double }
    private var boxes: [MovingBox] = []
    private var goodies: [Goodie] = []
    private var collected = Set<Int>()
    private var xRange: ClosedRange<CGFloat> = 0.03...0.97
    private var yRange: ClosedRange<CGFloat> = 0.1...0.95
    private var tabletop = false
    /// This round's moving boxes change direction mid-round.
    private var turns = false

    func startRound(_ ctx: RoundContext) {
        stage = ctx.stage
        collected = []
        let r = ctx.round
        telegraphDuration = max(2.0, 2.8 - Double(r) * 0.08) + ctx.settings.tvDelay
        liveDuration = max(3.2, 4.2 - Double(r) * 0.1)
        let headY = ctx.avgHeadY, footY = ctx.avgFootY, h = ctx.avgHeight
        // Tabletop: players sit close, so only heads and shoulders show. Bigger, slower buddies
        // stay around head height, and stars float within a head-dodge's reach.
        let table = ctx.settings.tabletop
        tabletop = table
        let top: CGFloat, bottom: CGFloat
        let wf = ctx.wf, hf = ctx.hf
        if table {
            top = clamp(headY - 0.3 * hf, 0.03, 0.4)
            bottom = clamp(headY + 0.38 * hf, top + 0.4 * hf, 0.98)
        } else {
            top = clamp(headY - h * 0.1, 0.04, 0.6)
            bottom = clamp(ctx.settings.upperBodyOnly ? headY + h * 0.55 : footY + 0.02, top + 0.25, 0.98)
        }
        xRange = 0.03...0.97
        yRange = top...bottom
        // Smaller boxes than before (Kelvin, 2026-12-10); tabletop players sit close, so a bit bigger there.
        let grow: CGFloat = table ? 1.3 : 1
        let total = min(stage.boxCount(round: r), table ? 5 : 7)
        let moving = stage.movingCount(round: r, of: total)
        turns = r >= stage.turnsFromRound
        // Faster every round, on top of each stage's own speed.
        let speedUp = (1 + CGFloat(r) * 0.1) * (table ? 0.8 : 1)
        // Directions open up as the match goes on: side to side first, then up and down and diagonal,
        // then turns mid-round.
        let paths: [Path] = r < 2 ? (stage.diagonal ? [.across, .diagonal] : [.across]) : Path.allCases
        let ps = ctx.poses
        var placed: [CGRect] = []
        boxes = []
        for i in 0..<total {
            let w = CGFloat.random(in: 0.07...0.1) * grow * wf, hh = CGFloat.random(in: 0.1...0.145) * grow * hf
            let still = i >= moving
            let maxX = 0.97 - w, maxY = max(top, bottom - hh)
            var rect = CGRect(x: 0.5, y: top, width: w, height: hh)
            for _ in 0..<12 {
                if still, (i - moving) % 2 == 0, !ps.isEmpty {
                    // Every other still box sits on someone's spot, at head or chest height and a little to one
                    // side, so they have to lean, duck or step away.
                    let pose = ps[(i + Int.random(in: 0..<ps.count)) % ps.count]
                    let y = (Bool.random() ? pose.head?.y : pose.shoulderMid?.y) ?? pose.center.y
                    let x = pose.center.x + CGFloat.random(in: -0.8...0.8) * w
                    rect.origin = CGPoint(x: clamp(x - w / 2, 0.03, maxX), y: clamp(y - hh / 2, top, maxY))
                } else {
                    rect.origin = CGPoint(x: CGFloat.random(in: 0.03...maxX), y: CGFloat.random(in: top...maxY))
                }
                if !placed.contains(where: { $0.insetBy(dx: -0.04, dy: -0.04).intersects(rect) }) { break }
            }
            placed.append(rect)
            var legs: [Leg] = []
            if !still {
                // The first mover always shows the newest direction, so each step up is easy to spot.
                let path = i == 0 && r >= 2 ? [Path.upDown, .diagonal].randomElement()! : paths.randomElement()!
                let v = CGFloat.random(in: stage.speed) * speedUp
                let sx: CGFloat = Bool.random() ? 1 : -1, sy: CGFloat = Bool.random() ? 1 : -1
                switch path {
                case .across: legs = [Leg(at: 0, vx: v * sx, vy: 0)]
                case .upDown: legs = [Leg(at: 0, vx: 0, vy: v * 0.75 * sy)]
                case .diagonal: legs = [Leg(at: 0, vx: v * 0.8 * sx, vy: v * 0.6 * sy)]
                }
                if turns {
                    // One surprise turn during the live part, two from round 6 or stage 8.
                    var at = telegraphDuration + liveDuration * Double.random(in: 0.2...0.4)
                    for _ in 0..<(r >= 5 || stage.rawValue >= 7 ? 2 : 1) {
                        guard let last = legs.last else { break }
                        legs.append(turn(last, at: at))
                        at += liveDuration * Double.random(in: 0.3...0.4)
                    }
                }
            }
            boxes.append(MovingBox(origin: rect, legs: legs, look: BoxLook(theme: stage.theme, variant: i + Int.random(in: 0..<4))))
        }

        // Stars to grab, from round 3 on, placed where players can reach them.
        goodies = []
        if r >= 2 {
            for i in 0..<stage.goodies {
                let anchor = ps.isEmpty ? nil : ps[i % ps.count]
                let ph = table ? 0.55 * hf : (anchor?.height ?? h)
                let cx = (table ? anchor?.head?.x : nil) ?? anchor?.center.x ?? CGFloat.random(in: 0.2...0.8)
                let cy = table ? clamp((anchor?.head?.y ?? headY) + 0.1, top + 0.1, bottom - 0.1) : (anchor?.center.y ?? (top + bottom) / 2)
                var c = CGPoint.zero
                for _ in 0..<10 {
                    let a = CGFloat.random(in: 0...(2 * .pi))
                    let d = ph * CGFloat.random(in: 0.25...0.42)
                    c = CGPoint(x: clamp(cx + cos(a) * d * wf * wf, 0.06, 0.94), y: clamp(cy - abs(sin(a)) * d * 1.1, top + 0.03, bottom - 0.05))
                    if !placed.contains(where: { $0.insetBy(dx: -0.04, dy: -0.04).contains(c) }) { break }
                }
                let drift = stage.driftingStars ? CGFloat.random(in: 0.015...0.03) * (Bool.random() ? 1 : -1) : 0
                goodies.append(Goodie(origin: c, radius: max(0.04, ph * 0.075), vx: drift, phase: Double.random(in: 0...6)))
            }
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

    /// A mid-round change of direction: straight back the way it came, or off at a new angle, sometimes with
    /// a burst of speed.
    private func turn(_ leg: Leg, at: Double) -> Leg {
        let speed = hypot(leg.vx, leg.vy)
        guard speed > 0 else { return Leg(at: at, vx: 0, vy: 0) }
        let ux = leg.vx / speed, uy = leg.vy / speed
        let angle: CGFloat = Bool.random() ? .pi : CGFloat.random(in: 0.35...0.65) * .pi * (Bool.random() ? 1 : -1)
        let v = speed * (Bool.random() ? 1.3 : 1)
        return Leg(at: at, vx: (ux * cos(angle) - uy * sin(angle)) * v, vy: (ux * sin(angle) + uy * cos(angle)) * v)
    }

    private func rect(_ b: MovingBox, t: Double) -> CGRect {
        let w = b.origin.width, h = b.origin.height
        // Distance travelled so far, leg by leg; bouncing off the edges is folded in by `reflect`.
        var dx: CGFloat = 0, dy: CGFloat = 0
        for (i, leg) in b.legs.enumerated() where leg.at < t {
            let end = i + 1 < b.legs.count ? min(t, b.legs[i + 1].at) : t
            dx += leg.vx * CGFloat(end - leg.at)
            dy += leg.vy * CGFloat(end - leg.at)
        }
        let x = reflect(b.origin.minX + dx, xRange.lowerBound, xRange.upperBound - w)
        let y = reflect(b.origin.minY + dy, yRange.lowerBound, max(yRange.lowerBound, yRange.upperBound - h))
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func center(_ g: Goodie, t: Double) -> CGPoint {
        CGPoint(x: reflect(g.origin.x + g.vx * CGFloat(t), 0.06, 0.94),
                y: g.origin.y + CGFloat(sin(t * 2.2 + g.phase)) * 0.012)
    }

    private var endTime: Double { telegraphDuration + liveDuration }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        let t: Double
        switch phase {
        case .telegraph: t = progress * telegraphDuration
        case .live: t = telegraphDuration + progress * liveDuration
        case .frozen: t = endTime
        }
        let solid = phase != .telegraph
        let alpha = phase == .telegraph ? 0.35 + 0.65 * progress : 1
        var out: [DrawItem] = boxes.map { .box(rect($0, t: t), solid: solid, alpha: alpha, look: $0.look) }
        for (i, g) in goodies.enumerated() {
            out.append(.goodie(center: center(g, t: t), radius: g.radius, solid: solid, collected: collected.contains(i)))
        }
        return out
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        let finals = boxes.map { rect($0, t: endTime) }
        let stars = goodies.map { (center($0, t: endTime), $0.radius) }
        let parts = BodyPart.scored(upperBodyOnly: settings.upperBodyOnly || tabletop)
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
            let outline = outlines[p.id] ?? []
            if outline.count > 20 {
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
            for part in hit { r.hitPoints += part.joints.compactMap { pose[$0] } }

            // Stars: any body part touching counts (joints or the body outline).
            var grabbed = 0
            for (i, s) in stars.enumerated() {
                let reach = s.1 * 1.3
                let touchJoint = pose.points.values.first { hypot($0.x - s.0.x, $0.y - s.0.y) <= reach }
                let touchOutline = outline.contains { hypot($0.x - s.0.x, $0.y - s.0.y) <= s.1 }
                if touchJoint != nil || touchOutline {
                    grabbed += 1
                    collected.insert(i)
                    r.goodPoints.append(touchJoint ?? s.0)
                }
            }

            r.delta = grabbed * 3 - hit.reduce(0) { $0 + $1.penalty }
            if hit.isEmpty {
                r.clean = true
                r.bonus = 5
                r.note = grabbed > 0 ? "Star grabbed! Clean!" : "Clean!"
            } else {
                r.note = grabbed > 0 ? "Star, but bonked!" : (hit.contains(.head) ? "Bonk on the head!" : "Bonked by a buddy!")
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
        case .telegraph: return turns ? "Careful, they turn!" : (goodies.isEmpty ? "Watch them move..." : "Spot the stars...")
        case .live: return goodies.isEmpty ? "DODGE!" : "DODGE & GRAB!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Statue Tag

final class StatueTagMode: GameMode {
    let kind = ModeKind.statueTag
    private(set) var telegraphDuration = 3.5
    private(set) var liveDuration = 2.5

    private var grace = 0.6
    private var greenStart: [Int: Pose] = [:]
    private var danced: [Int: CGFloat] = [:]
    private var baseline: [Int: Pose] = [:]
    private var moved: [Int: [CGPoint]] = [:]
    private var maxMotion: [Int: CGFloat] = [:]
    private let freezeLimit: CGFloat = 0.06
    private let danceNeeded: CGFloat = 0.12
    private var tabletop = false

    func startRound(_ ctx: RoundContext) {
        telegraphDuration = Double.random(in: 3.0...5.0) + ctx.settings.tvDelay
        liveDuration = min(4.0, 2.2 + Double(ctx.round) * 0.3)
        grace = 0.5 + ctx.settings.tvDelay
        tabletop = ctx.settings.tabletop
        greenStart = [:]
        danced = [:]
        baseline = [:]
        moved = [:]
        maxMotion = [:]
    }

    private func motion(_ a: Pose, _ b: Pose) -> (CGFloat, [CGPoint]) {
        var sum: CGFloat = 0, n: CGFloat = 0
        var movers: [CGPoint] = []
        for (j, pt) in a.points {
            guard let q = b[j] else { continue }
            let d = hypot(pt.x - q.x, pt.y - q.y) / max(a.height, 0.05)
            sum += d
            n += 1
            if d > freezeLimit * 1.6 { movers.append(pt) }
        }
        return (n >= 4 ? sum / n : 0, movers)
    }

    func tick(phase: RoundPhase, elapsed: Double, players: [Player]) {
        for p in players {
            guard let pose = p.pose else { continue }
            switch phase {
            case .telegraph:
                // Green light: reward dancing (how far joints travel from where they started).
                if let start = greenStart[p.id] {
                    danced[p.id] = max(danced[p.id] ?? 0, motion(pose, start).0)
                } else {
                    greenStart[p.id] = pose
                }
            case .live:
                guard elapsed >= grace else { continue }
                guard let base = baseline[p.id] else {
                    baseline[p.id] = pose
                    continue
                }
                let (m, movers) = motion(pose, base)
                if m > (maxMotion[p.id] ?? 0) {
                    maxMotion[p.id] = m
                    moved[p.id] = movers
                }
            case .frozen:
                break
            }
        }
    }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        [.light(green: phase == .telegraph)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            let didDance = (danced[p.id] ?? 0) >= danceNeeded
            if baseline[p.id] == nil {
                r.note = "Not seen"
            } else if (maxMotion[p.id] ?? 0) > freezeLimit {
                r.hitPoints = moved[p.id] ?? []
                if r.hitPoints.isEmpty, let pose = poses[p.id] { r.hitPoints = Array(pose.points.values) }
                r.delta = didDance ? 1 : 0
                r.note = "Wobbly!"
            } else {
                r.delta = 3 + (didDance ? 1 : 0)
                r.goodPoints = poses[p.id].map { Array($0.points.values) } ?? []
                r.note = didDance ? "Great dance, perfect statue!" : "Perfect statue!"
                r.clean = true
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return tabletop ? "GREEN LIGHT! Wiggle!" : "GREEN LIGHT! Dance!"
        case .live: return "FREEZE!"
        case .frozen: return "SNAP!"
        }
    }
}

// MARK: - Funny Faces

/// A face to copy. Checked from face landmarks at the snapshot, so it works best close up (tabletop).
enum FaceGoal: Int, CaseIterable {
    case bigO, sleepy, wink, tilt, peek, cheeky

    var title: String {
        switch self {
        case .bigO: return "Big O mouth!"
        case .sleepy: return "Sleepy eyes!"
        case .wink: return "Wink!"
        case .tilt: return "Tilt your head!"
        case .peek: return "Look to the side!"
        case .cheeky: return "Wink + big O!"
        }
    }

    func matches(_ f: VisionJobs.FaceReading) -> Bool {
        let mouthOpen = f.mouthOpen > 0.09
        let closedA = f.eyeA < 0.17, closedB = f.eyeB < 0.17
        let openA = f.eyeA > 0.22, openB = f.eyeB > 0.22
        let wink = (closedA && openB) || (closedB && openA)
        switch self {
        case .bigO: return mouthOpen
        case .sleepy: return closedA && closedB
        case .wink: return wink
        case .tilt: return abs(f.roll) > 0.26
        case .peek: return abs(f.yaw) > 0.3
        case .cheeky: return wink && mouthOpen
        }
    }
}

final class FunnyFacesMode: GameMode {
    let kind = ModeKind.funnyFaces
    private(set) var telegraphDuration = 3.0
    private(set) var liveDuration = 2.0
    private var goal: FaceGoal = .bigO
    private var lastGoal: FaceGoal?
    private var faces: [Int: VisionJobs.FaceReading] = [:]

    var needsFaces: Bool { true }

    func startRound(_ ctx: RoundContext) {
        // Easy faces first; the combo face only from round 4.
        let pool = FaceGoal.allCases.filter { $0 != lastGoal && ($0 != .cheeky || ctx.round >= 3) }
        goal = pool.randomElement() ?? .bigO
        lastGoal = goal
        telegraphDuration = 2.6 + ctx.settings.tvDelay
        liveDuration = max(1.4, 2.2 - Double(ctx.round) * 0.1)
        faces = [:]
    }

    func setFaces(_ faces: [Int: VisionJobs.FaceReading]) { self.faces = faces }

    func items(phase: RoundPhase, progress: Double) -> [DrawItem] {
        [.facePrompt(goal.rawValue, live: phase != .telegraph)]
    }

    func judge(poses: [Int: Pose], outlines: [Int: [CGPoint]], players: [Player], settings: GameSettings) -> [Int: RoundResult] {
        var out: [Int: RoundResult] = [:]
        for p in players {
            var r = RoundResult()
            guard let f = faces[p.id] else {
                r.note = poses[p.id] == nil ? "Not seen" : "Face hidden!"
                out[p.id] = r
                continue
            }
            if goal.matches(f) {
                r.delta = 5
                r.clean = true
                r.streakEligible = true
                r.goodPoints = [f.center]
                r.note = ["Nailed it!", "So silly!", "Perfect copy!"].randomElement()!
            } else {
                r.delta = 1
                r.streakEligible = true
                r.note = "Nice try!"
            }
            out[p.id] = r
        }
        return out
    }

    func banner(phase: RoundPhase) -> String {
        switch phase {
        case .telegraph: return "Get ready..."
        case .live: return "MAKE THE FACE!"
        case .frozen: return "SNAP!"
        }
    }
}
