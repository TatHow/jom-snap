import SwiftUI

// Party-game presentation: the Snappy mascot, big GO!/SNAP! splashes, the paged game board menu,
// and the how-to-play screen where everyone raises their hands when ready.

private struct PortraitLayoutKey: EnvironmentKey {
    static let defaultValue = false
}

private struct TopCutoutKey: EnvironmentKey {
    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {
    /// The game screen is upright (tabletop mode held in portrait).
    var portraitLayout: Bool {
        get { self[PortraitLayoutKey.self] }
        set { self[PortraitLayoutKey.self] = newValue }
    }

    /// How far the phone's Dynamic Island or notch reaches down from the top edge, in points (0 on the TV).
    var topCutout: CGFloat {
        get { self[TopCutoutKey.self] }
        set { self[TopCutoutKey.self] = newValue }
    }
}

/// "Jom Snap!" with a pill saying where you are, at the top left of the staging and results screens.
/// Upright, the pill drops under the title, below the Dynamic Island or notch, so it can't be hidden.
struct ScreenHeader: View {
    let text: String
    let scale: CGFloat
    @Environment(\.portraitLayout) private var portrait
    @Environment(\.topCutout) private var cutout

    var body: some View {
        if portrait {
            ZStack(alignment: .topLeading) {
                title.padding(.top, 16 * scale)
                // The safe area reaches a little past the cutout itself, so 6 points less still clears it.
                PillBanner(text: text, size: 22 * scale)
                    .padding(.top, max(72 * scale, cutout - 6))
            }
        } else {
            HStack(spacing: 12 * scale) {
                title
                PillBanner(text: text, size: 22 * scale)
            }
            .padding(.top, 16 * scale)
        }
    }

    private var title: some View {
        Text("Jom Snap!")
            .font(Theme.font(44 * scale, .black)).foregroundStyle(Theme.sun)
            .outlined(Theme.navy, width: 2.5 * scale)
    }
}

// MARK: - Snappy, the camera mascot

/// Jom Snap!'s host: a little camera with a lens eye, legs and a flash bulb. Drawn in code, no assets.
struct Snappy: View {
    var size: CGFloat
    var mood: Mood = .happy
    var time: Double = 0

    enum Mood { case happy, excited, wow }

    var body: some View {
        let s = size
        ZStack {
            // Legs.
            HStack(spacing: s * 0.22) {
                Capsule().fill(Theme.navy).frame(width: s * 0.09, height: s * 0.22)
                Capsule().fill(Theme.navy).frame(width: s * 0.09, height: s * 0.22)
            }
            .offset(y: s * 0.38)
            // Body.
            RoundedRectangle(cornerRadius: s * 0.18)
                .fill(LinearGradient(colors: [Theme.coral, Color(red: 0.95, green: 0.25, blue: 0.4)], startPoint: .top, endPoint: .bottom))
                .frame(width: s * 0.86, height: s * 0.62)
                .overlay(RoundedRectangle(cornerRadius: s * 0.18).stroke(Color.white, lineWidth: s * 0.04))
                .offset(y: s * 0.05)
            // Flash bulb and shutter button.
            RoundedRectangle(cornerRadius: s * 0.05).fill(Theme.sun)
                .frame(width: s * 0.2, height: s * 0.12)
                .overlay(RoundedRectangle(cornerRadius: s * 0.05).stroke(Color.white, lineWidth: s * 0.025))
                .offset(x: -s * 0.24, y: -s * 0.3)
            Capsule().fill(Color.white).frame(width: s * 0.14, height: s * 0.07).offset(x: s * 0.26, y: -s * 0.28)
            // Lens eye.
            Circle().fill(Color.white).frame(width: s * 0.44)
                .offset(y: s * 0.05)
            Circle().fill(Theme.navy).frame(width: s * 0.34)
                .overlay(Circle().fill(Color(red: 0.35, green: 0.6, blue: 1)).frame(width: s * 0.18))
                .overlay(Circle().fill(Color.white).frame(width: s * 0.08).offset(x: -s * 0.06, y: -s * 0.06))
                .scaleEffect(mood == .wow ? 1.12 : 1)
                .offset(y: s * 0.05)
            // Cheeks and mouth.
            HStack(spacing: s * 0.5) {
                Circle().fill(Color.pink.opacity(0.6)).frame(width: s * 0.09)
                Circle().fill(Color.pink.opacity(0.6)).frame(width: s * 0.09)
            }
            .offset(y: s * 0.2)
            mouth.offset(y: s * 0.3)
        }
        .frame(width: s, height: s)
        .offset(y: CGFloat(sin(time * 3)) * s * 0.03)
        .rotationEffect(.degrees(sin(time * 2) * 3))
    }

    @ViewBuilder private var mouth: some View {
        switch mood {
        case .happy:
            Capsule().fill(Theme.navy).frame(width: size * 0.16, height: size * 0.04)
        case .excited:
            UnevenRoundedRectangle(bottomLeadingRadius: size * 0.08, bottomTrailingRadius: size * 0.08)
                .fill(Theme.navy).frame(width: size * 0.18, height: size * 0.08)
        case .wow:
            Ellipse().fill(Theme.navy).frame(width: size * 0.09, height: size * 0.11)
        }
    }
}

// MARK: - GO! and SNAP! splashes

struct SplashLayer: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat

    var body: some View {
        ZStack {
            if engine.phase == .live && engine.elapsed < 0.9 {
                splash("GO!", colors: [Theme.mint, Color(red: 0.1, green: 0.7, blue: 0.5)], t: engine.elapsed / 0.9)
            } else if engine.phase == .snapshot {
                splash("SNAP!", colors: [Theme.sun, Color(red: 1, green: 0.55, blue: 0.1)], t: min(1, engine.elapsed / 0.9))
            }
        }
        .allowsHitTesting(false)
    }

    private func splash(_ text: String, colors: [Color], t: Double) -> some View {
        // Laid out at its biggest (peak 1.05) and only ever scaled down, so the text stays sharp: SwiftUI
        // draws text at its layout size and then scales the pixels. The text is kept straight for the same reason.
        let peak = 1.05
        let pop = (t < 0.25 ? 0.4 + 2.6 * t : 1.05 - 0.05 * t) / peak
        let k = scale * peak
        return ZStack {
            BurstShape(points: 14)
                .fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                .overlay(BurstShape(points: 14).stroke(Color.white, lineWidth: 10 * k))
                .frame(width: 520 * k, height: 340 * k)
                .rotationEffect(.degrees(t * 25))
            Text(text)
                .font(Theme.font(150 * k, .black))
                .foregroundStyle(.white)
                .outlined(Theme.navy, width: 5 * k)
        }
        .scaleEffect(pop)
        .opacity(t > 0.8 ? (1 - t) * 5 : 1)
    }
}

/// A comic-book burst.
struct BurstShape: Shape {
    let points: Int

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let n = points * 2
        for i in 0...n {
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi - .pi / 2
            let k: CGFloat = i % 2 == 0 ? 1 : 0.72
            let q = CGPoint(x: c.x + cos(a) * rect.width / 2 * k, y: c.y + sin(a) * rect.height / 2 * k)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Staging screen: live camera, players, and the game picker

/// Floats over the live camera on the staging screen. Tiles and arrows are see-through so everyone can
/// still see themselves. The main player's real hand is the pointer (see `GameEngine.updateMenu`).
struct StagingOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait

    private var tiles: [MenuTile] { MenuPages.tiles(engine.menuPage, portrait: portrait) }
    private var stages: [GameStage] { engine.menuRange.compactMap { $0 < GameStage.count ? GameStage(kind: engine.stagesFor, index: $0) : nil } }
    /// Tiles are two rows deep now (Kelvin, 2026-12-11: "Put more game tiles per screen"), so their contents are smaller.
    private var tileScale: CGFloat { scale * MenuLayout.tileScale(portrait: portrait) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ScreenHeader(text: headerText, scale: scale)
                .padding(.leading, 24 * scale)

            if engine.showingStages {
                ForEach(Array(stages.enumerated()), id: \.element) { i, stage in
                    let r = MenuLayout.rect(i, count: stages.count, portrait: portrait)
                    let hovered = engine.menuHover == i
                    StageTile(stage: stage, earned: engine.stars(stage), scale: tileScale * 1.5, hovered: hovered,
                              progress: hovered ? engine.menuHoverProgress : 0, time: engine.clock)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                        .onTapGesture { engine.pick(stage: stage) }
                }
            } else {
                ForEach(Array(tiles.enumerated()), id: \.element) { i, tile in
                    let r = MenuLayout.rect(i, count: tiles.count, portrait: portrait)
                    let hovered = engine.menuHover == i
                    MenuTileView(tile: tile, scale: tileScale, compact: true, hovered: hovered,
                                 progress: hovered ? engine.menuHoverProgress : 0, time: engine.clock)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                        .onTapGesture { engine.choose(tile) }
                }
            }

            arrow(-1)
            if engine.menuHasPages { arrow(1) }

            TeamStrip(players: engine.players, clock: engine.clock, scale: scale)
                .frame(width: size.width)
                .position(x: size.width / 2, y: size.height - 118 * scale)

            hintCard
                .frame(width: size.width)
                .position(x: size.width / 2, y: size.height - 46 * scale)

            if let c = engine.menuCursor {
                HandPointer(color: engine.pointerColor,
                            progress: engine.menuHover != nil || engine.menuArrow != nil ? engine.menuHoverProgress : 0,
                            hold: engine.pickHold, scale: scale)
                    .position(x: c.x * size.width, y: c.y * size.height)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(Theme.bounce, value: engine.menuHover)
        .animation(Theme.bounce, value: engine.menuArrow)
        .animation(Theme.bounce, value: engine.showingStages)
        .animation(Theme.bounce, value: engine.menuPage)
    }

    private var headerText: String {
        if engine.showingStages {
            let pages = MenuPages.pageCount(engine.menuTotal, portrait: portrait)
            return "\(engine.stagesFor.title): pick a stage" + (pages > 1 ? " · \(engine.menuPage + 1)/\(pages)" : "")
        }
        let pages = MenuPages.pageCount(engine.menuTotal, portrait: portrait)
        return "Pick a game · \(engine.menuPage + 1)/\(pages)"
    }

    private func arrow(_ d: Int) -> some View {
        let r = MenuLayout.arrowRect(d, portrait: portrait)
        // Laid out at the hovered size and shrunk when idle, never scaled above 1 (keeps the symbol sharp).
        let side = min(r.width * size.width, r.height * size.height) * 0.8 * 1.1
        let hovered = engine.menuArrow == d
        // On the first page the left arrow goes back: from the stages to the games, from the games to
        // "Who's playing?".
        let back = d < 0 && engine.menuPage == 0
        let players = back && !engine.showingStages
        return ZStack {
            Circle().fill(Color.white.opacity(hovered ? 0.55 : 0.3))
            Circle().stroke(Color.white, lineWidth: 5 * scale)
            Circle().trim(from: 0, to: hovered ? engine.menuHoverProgress : 0)
                .stroke(Theme.sun, style: StrokeStyle(lineWidth: 10 * scale, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(-8 * scale)
            if players {
                // Inside the circle: on a phone held sideways the camera cutout can sit right under the arrow.
                VStack(spacing: side * 0.02) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: side * 0.3, weight: .black))
                    Text("Players")
                        .font(Theme.font(side * 0.15, .black))
                        .fixedSize()
                }
                .foregroundStyle(.white)
                .shadow(color: Theme.navy.opacity(0.6), radius: 0, x: 0, y: 2 * scale)
            } else {
                Image(systemName: back ? "arrow.uturn.backward" : (d < 0 ? "arrowtriangle.backward.fill" : "arrowtriangle.forward.fill"))
                    .font(.system(size: side * 0.42, weight: .black))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.navy.opacity(0.6), radius: 0, x: 0, y: 3 * scale)
            }
        }
        .frame(width: side, height: side)
        .scaleEffect(hovered ? 1 : 1 / 1.1)
        .position(x: r.midX * size.width, y: r.midY * size.height)
        .onTapGesture { engine.turnPage(d) }
    }

    private var hintCard: some View {
        HintCard(text: hoverHint ?? engine.hint, crown: engine.mainPlayer != nil, scale: scale)
    }

    /// The tiles are small, so the hovered game's how-to (or the stage's twist) shows in the hint card instead.
    private var hoverHint: String? {
        guard let i = engine.menuHover else { return nil }
        if engine.showingStages {
            guard i < stages.count else { return nil }
            let st = stages[i]
            return "Stage \(st.number): \(st.title) · \(st.twist)"
        }
        guard i < tiles.count else { return nil }
        switch tiles[i] {
        case let .mode(k): return "\(k.title): \(k.howTo)"
        case .party: return "Party Mode: 3 random games, one big scoreboard!"
        }
    }
}

/// The main player's hand, drawn where their real hand is, with a ring that fills while they hold still.
struct HandPointer: View {
    let color: Color
    let progress: Double
    /// Seconds a full hold takes, for the countdown next to the hand.
    let hold: Double
    let scale: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.75))
            Circle().stroke(Color.white, lineWidth: 5 * scale)
            Circle().trim(from: 0, to: progress)
                .stroke(Theme.sun, style: StrokeStyle(lineWidth: 9 * scale, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(-9 * scale)
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 38 * scale, weight: .bold))
                .foregroundStyle(.white)
            if progress > 0 {
                Text("\(max(1, Int(ceil((1 - progress) * hold))))")
                    .font(Theme.font(30 * scale, .black)).foregroundStyle(.white)
                    .outlined(Theme.navy, width: 2 * scale)
                    .offset(x: 52 * scale, y: -30 * scale)
            }
        }
        .frame(width: 78 * scale, height: 78 * scale)
        .shadow(color: color, radius: 14 * scale)
    }
}

// MARK: - Who's playing?

/// "Who's playing?" (Kelvin, 2026-12-11): the live camera with a tag over everyone in frame (found, checking,
/// or not a player yet), the players found so far in seats along the bottom, and "Let's play!" at the top.
/// The main player holds a hand on it to lock the players and go to the game picker. Only saved players can
/// play; new players are added on the phone first.
struct IdentifyOverlay: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared
    let scale: CGFloat
    let size: CGSize
    /// Phone only (the TV can't be touched): opens the players page, where new players are added.
    var onPlayers: (() -> Void)?
    @Environment(\.portraitLayout) private var portrait

    private var team: [Player] { engine.identifyTeam }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ScreenHeader(text: "Who's playing?", scale: scale)
                .padding(.leading, 24 * scale)

            goTile

            TeamSeats(team: team, mainID: engine.mainPlayer?.id, scale: scale, onAdd: onPlayers,
                      addTitle: store.profiles.isEmpty ? "Add players" : "New player")
                .frame(width: size.width)
                .position(x: size.width / 2, y: size.height - 150 * scale)

            HintCard(text: engine.hint, crown: engine.mainPlayer != nil, scale: scale)
                .frame(width: size.width)
                .position(x: size.width / 2, y: size.height - 46 * scale)

            if let c = engine.menuCursor {
                HandPointer(color: engine.pointerColor, progress: engine.menuHover != nil ? engine.menuHoverProgress : 0,
                            hold: engine.pickHold, scale: scale)
                    .position(x: c.x * size.width, y: c.y * size.height)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(Theme.bounce, value: engine.menuHover)
        .animation(Theme.bounce, value: team.map(\.id))
    }

    private var goTile: some View {
        let r = IdentifyLayout.goRect(portrait: portrait)
        let ready = !team.isEmpty
        let hovered = ready && engine.menuHover == 0
        let names = GameEngine.joined(team.map(\.name))
        return PickerTileView(title: "Let's play!", subtitle: ready ? "Lock in \(names)" : "Find a saved player first",
                              art: "TileArcade",
                              colors: ready ? [Theme.mint, Color(red: 0.1, green: 0.62, blue: 0.5)] : [Color.gray, Color.gray.opacity(0.7)],
                              scale: scale * (portrait ? 0.62 : 0.56), hovered: hovered,
                              progress: hovered ? engine.menuHoverProgress : 0, time: engine.clock)
            .opacity(ready ? 1 : 0.5)
            .frame(width: r.width * size.width, height: r.height * size.height)
            .position(x: r.midX * size.width, y: r.midY * size.height)
            .onTapGesture { engine.lockPlayers() }
    }
}

/// The players found on "Who's playing?", in the order they get locked (priority, so colors match), then the
/// open seats. Four seats: only 4 can play. On the phone (tabletop mode) a "New player" card follows them.
struct TeamSeats: View {
    let team: [Player]
    let mainID: Int?
    let scale: CGFloat
    /// Phone only (the TV can't be touched): opens the players page, where new players are added.
    var onAdd: (() -> Void)?
    var addTitle = "New player"

    var body: some View {
        HStack(spacing: 14 * scale) {
            ForEach(0..<4, id: \.self) { i in
                if i < team.count {
                    seat(team[i])
                } else {
                    openSeat
                }
            }
            if let onAdd {
                Button(action: onAdd) { addCard }.buttonStyle(.plain)
            }
        }
    }

    private var addCard: some View {
        VStack(spacing: 4 * scale) {
            Image(systemName: "person.crop.circle.badge.plus")
                .font(.system(size: 38 * scale, weight: .black))
                .frame(width: 64 * scale, height: 64 * scale)
            Text(addTitle)
                .font(Theme.font(17 * scale, .black))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(Theme.navy)
        .frame(width: 128 * scale)
        .padding(.vertical, 8 * scale)
        .background(RoundedRectangle(cornerRadius: 24 * scale).fill(Theme.sun.opacity(0.85)))
        .partyCard(Theme.sun, radius: 24 * scale, scale: scale * 0.6)
    }

    private func seat(_ p: Player) -> some View {
        VStack(spacing: 4 * scale) {
            AvatarView(player: p, size: 64 * scale)
                .overlay(alignment: .bottomTrailing) { FoundTick(size: 26 * scale).offset(x: 6 * scale, y: 2 * scale) }
                .overlay(alignment: .top) {
                    if p.id == mainID {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 22 * scale, weight: .black))
                            .foregroundStyle(Theme.sun)
                            .shadow(color: Theme.navy.opacity(0.6), radius: 0, x: 0, y: 2 * scale)
                            .offset(y: -24 * scale)
                    }
                }
            Text(p.name)
                .font(Theme.font(18 * scale, .black))
                .foregroundStyle(Theme.navy)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(width: 128 * scale)
        .padding(.vertical, 8 * scale)
        .background(RoundedRectangle(cornerRadius: 24 * scale).fill(p.color.opacity(0.55)))
        .partyCard(p.color, radius: 24 * scale, scale: scale * 0.6)
    }

    private var openSeat: some View {
        VStack(spacing: 4 * scale) {
            Text("?")
                .font(Theme.font(30 * scale, .black))
                .foregroundStyle(.white)
                .frame(width: 64 * scale, height: 64 * scale)
                .overlay(Circle().stroke(Color.white, style: StrokeStyle(lineWidth: 4 * scale, dash: [10 * scale, 7 * scale])))
            Text("Open")
                .font(Theme.font(18 * scale, .black))
                .foregroundStyle(.white)
        }
        .frame(width: 128 * scale)
        .padding(.vertical, 8 * scale)
        .background(RoundedRectangle(cornerRadius: 24 * scale).fill(Theme.navy.opacity(0.35)))
        .overlay(RoundedRectangle(cornerRadius: 24 * scale).stroke(Color.white.opacity(0.5), lineWidth: 2 * scale))
    }
}

/// On the game picker: the locked players, with a padlock. Someone the camera can't see right now is faded,
/// with a "?" (they come back when their face is seen again).
struct TeamStrip: View {
    let players: [Player]
    let clock: Double
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 10 * scale) {
            Image(systemName: "lock.fill")
                .font(.system(size: 20 * scale, weight: .black))
                .foregroundStyle(Theme.navy)
            ForEach(players) { p in
                let gone = clock - p.lastSeen > 2
                HStack(spacing: 6 * scale) {
                    AvatarView(player: p, size: 38 * scale)
                        .overlay {
                            if gone {
                                Text("?").font(Theme.font(24 * scale, .black)).foregroundStyle(.white)
                                    .frame(width: 38 * scale, height: 38 * scale)
                                    .background(Circle().fill(Theme.navy.opacity(0.55)))
                            }
                        }
                    Text(p.name)
                        .font(Theme.font(16 * scale, .black))
                        .foregroundStyle(Theme.navy)
                        .lineLimit(1)
                }
                .opacity(gone ? 0.6 : 1)
            }
        }
        .padding(.leading, 14 * scale).padding(.trailing, 16 * scale).padding(.vertical, 6 * scale)
        .partyCard(radius: 26 * scale, scale: scale * 0.6)
    }
}

struct MenuTileView: View {
    let tile: MenuTile
    let scale: CGFloat
    var compact = false
    let hovered: Bool
    let progress: Double
    let time: Double

    var body: some View {
        switch tile {
        case let .mode(k):
            PickerTileView(title: k.title, subtitle: k.howTo, art: k.art, colors: k.colors, isNew: k.isNew, compact: compact,
                           scale: scale, hovered: hovered, progress: progress, time: time)
        case .party:
            PickerTileView(title: "Party Mode", subtitle: "3 random games, one big scoreboard!", art: "TileParty",
                           colors: [Theme.sun, Theme.coral], compact: compact, scale: scale, hovered: hovered, progress: progress, time: time)
        }
    }
}

/// A see-through tile over the live camera, picked by holding the hand on it (staging and results screens).
struct PickerTileView: View {
    let title: String
    let subtitle: String
    /// A rendered Kenney 3D model (CC0) from the asset catalog.
    let art: String
    let colors: [Color]
    var isNew = false
    /// Small tiles (the two-row game picker): no subtitle, which shows in the hint card instead.
    var compact = false
    let scale: CGFloat
    let hovered: Bool
    let progress: Double
    let time: Double

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 36 * scale)
        VStack(spacing: 8 * scale) {
            ZStack {
                Circle().fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                Circle().stroke(Color.white, lineWidth: 6 * scale)
                // Rendered Kenney 3D model (CC0), big enough to stay sharp at 3x.
                Image(art)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 112 * scale, height: 112 * scale)
                    .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: 4 * scale)
            }
            .frame(width: 130 * scale, height: 130 * scale)
            .rotationEffect(.degrees(hovered ? sin(time * 8) * 6 : 0))
            // Big, solid outline and two lines allowed, so names stay sharp instead of being shrunk.
            Text(title)
                .font(Theme.font(46 * scale, .black))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .outlined(Theme.navy, width: 3 * scale)
                .padding(.horizontal, 12 * scale)
            if hovered && !compact {
                Text(subtitle)
                    .font(Theme.font(20 * scale, .bold))
                    .foregroundStyle(.white)
                    .outlined(Theme.navy.opacity(0.6), width: 1.5 * scale)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 20 * scale)
            }
            if hovered {
                ChunkyBar(value: progress, width: (compact ? 170 : 220) * scale, height: 22 * scale)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // See-through, so players can still see themselves behind the tiles.
        .background(shape.fill(LinearGradient(colors: colors.map { $0.opacity(hovered ? 0.5 : 0.3) }, startPoint: .top, endPoint: .bottom)))
        .overlay(shape.stroke(hovered ? Color.white : Color.white.opacity(0.75), lineWidth: (hovered ? 8 : 5) * scale))
        .overlay(shape.stroke(Theme.sun, lineWidth: hovered ? 14 * scale : 0).padding(-10 * scale))
        .overlay(alignment: .topTrailing) {
            if isNew {
                Text("NEW!")
                    .font(Theme.font(22 * scale, .black)).foregroundStyle(Theme.navy)
                    .padding(.horizontal, 12 * scale).padding(.vertical, 4 * scale)
                    .background(Capsule().fill(Theme.sun))
                    .overlay(Capsule().stroke(Color.white, lineWidth: 3 * scale))
                    .offset(x: 8 * scale, y: -10 * scale)
            }
        }
        // Idle tiles sit slightly smaller; the hovered one is shown at full size (never zoomed above 1).
        .scaleEffect(hovered ? 1 : 0.95)
    }
}

/// The yellow hint card along the bottom of the staging and results screens.
struct HintCard: View {
    let text: String
    let crown: Bool
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 8 * scale) {
            if crown {
                Image(systemName: "crown.fill").foregroundStyle(Theme.sun)
            }
            Text(text)
                .foregroundStyle(Theme.navy)
                .lineLimit(2)
                // A long hint gets a slightly smaller font (still drawn sharp) rather than being cut off.
                .minimumScaleFactor(0.75)
                .multilineTextAlignment(.center)
        }
        .font(Theme.font(22 * scale, .heavy))
        .padding(.horizontal, 22 * scale).padding(.vertical, 10 * scale)
        .partyCard(Theme.sun, radius: 26 * scale, scale: scale * 0.8)
        .padding(.horizontal, 40 * scale)
    }
}

// MARK: - Title screen

/// The first screen, in a warm "photo studio" style: a spotlight on the crew (Kenney CC0 3D models rendered to
/// large PNGs: the fox and two space buddies) around Snappy on a podium, polaroids, a big START, the
/// gallery, and the saved players bottom right (first 4, then "+N"). The camera is off here.
/// Laid out on a 1280 × 720 design (landscape) or stacked when upright.
struct TitleOverlay: View {
    @ObservedObject var engine: GameEngine
    @ObservedObject private var store = ProfileStore.shared
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait
    /// Phone-only tap targets (the TV can't be touched).
    var onPlayers: (() -> Void)?
    var onGallery: (() -> Void)?

    private var t: Double { engine.clock }

    /// The title's own scale: the screen's game scale (which tabletop mode boosts by 1.25), capped so the
    /// whole 1280 × 720 design (760 × 1280 upright) fits inside a margin on any screen shape, e.g. iPhone Duo.
    private var k: CGFloat {
        let fit = portrait ? min((size.width - 40) / 760, (size.height - 60) / 1280)
                           : min((size.width - 60) / 1280, (size.height - 40) / 720)
        return max(0.3, min(scale, fit))
    }

    var body: some View {
        ZStack {
            TitleBackdrop(scale: k, portrait: portrait)
            if portrait { portraitLayout } else { landscapeLayout }
            CornerBrackets(scale: k)
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    // Positions are in a 1280 × 720 design, scaled and centered on the real screen.
    private func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        // Across: uniform scale, centered. Down: spread over the full height so taller screens don't leave
        // empty bands, while the items themselves keep the uniform scale.
        let ox = (size.width - 1280 * k) / 2
        let sy = max(k, (size.height - 40) / 720), oy = (size.height - 720 * sy) / 2
        return CGPoint(x: ox + x * k, y: oy + y * sy)
    }

    private var landscapeLayout: some View {
        ZStack {
            Polaroid(characters: ["CrewPanda", "CrewPink"], tilt: -8, scale: k).position(at(960, 120))
            Polaroid(characters: ["CrewChick"], tilt: 10, scale: k * 0.8).position(at(1130, 180))
            Polaroid(characters: ["CrewGreen", "CrewFox"], tilt: -10, scale: k * 0.9).position(at(70, 380))
            Polaroid(characters: ["CrewPurple", "CrewPanda"], tilt: 12, scale: k * 0.8).position(at(590, 330))
            CrewStage(scale: k, time: t).position(at(350, 520))
            TitleLogo(scale: k).position(at(330, 165))
            StartButton(scale: k, time: t) { engine.startFromTitle() }.position(at(870, 390))
            GalleryButton(scale: k) { onGallery?() }.position(at(1180, 390))
            playersStrip.position(at(980, 640))
        }
    }

    private var portraitLayout: some View {
        VStack(spacing: 18 * k) {
            TitleLogo(scale: k * 1.1)
                .frame(height: 300 * k)
            // The fox's ears rise above the stage's own frame, so leave room for the logo's "PARTY GAME!" tag.
            CrewStage(scale: k * 1.1, time: t)
                .frame(height: 420 * k)
                .padding(.top, 48 * k)
            StartButton(scale: k * 1.15, time: t) { engine.startFromTitle() }
            GalleryButton(scale: k * 1.1) { onGallery?() }
            playersStrip
        }
        .frame(width: size.width, height: size.height)
    }

    private var playersStrip: some View {
        let shown = Array(store.profiles.prefix(4))
        let more = store.profiles.count - shown.count
        return HStack(alignment: .top, spacing: 20 * k) {
            if shown.isEmpty {
                Text("No players yet · tap to add")
                    .font(Theme.font(20 * k, .black)).foregroundStyle(Theme.navy)
                    .padding(.horizontal, 18 * k).padding(.vertical, 10 * k)
                    .background(Capsule().fill(Color.white).overlay(Capsule().stroke(Theme.navy, lineWidth: 3 * k)))
            }
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, p in
                VStack(spacing: 4 * k) {
                    ProfileBubble(profile: p, size: 72 * k)
                        .overlay(alignment: .topTrailing) { badge(i, color: p.color).offset(x: 12 * k, y: -6 * k) }
                    nameTag(p.name)
                }
            }
            if more > 0 {
                VStack(spacing: 4 * k) {
                    Text("+\(more)")
                        .font(Theme.font(28 * k, .black)).foregroundStyle(Theme.navy)
                        .frame(width: 72 * k, height: 72 * k)
                        .background(Circle().fill(Color.white))
                        .overlay(Circle().stroke(Theme.navy, style: StrokeStyle(lineWidth: 4 * k, dash: [8 * k, 6 * k])))
                    nameTag("All…")
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onPlayers?() }
    }

    private func badge(_ i: Int, color: Color) -> some View {
        Group {
            if i == 0 {
                Image(systemName: "crown.fill").font(.system(size: 13 * k, weight: .black)).foregroundStyle(Theme.sun)
            } else {
                Text("P\(i + 1)").font(Theme.font(14 * k, .black)).foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 7 * k).padding(.vertical, 2 * k)
        .background(Capsule().fill(i == 0 ? Theme.navy : color).overlay(Capsule().stroke(Color.white, lineWidth: 3 * k)))
    }

    private func nameTag(_ s: String) -> some View {
        Text(s)
            .font(Theme.font(14 * k, .black)).foregroundStyle(Theme.navy).lineLimit(1)
            .frame(width: 78 * k)
            .padding(.vertical, 3 * k)
            .background(Capsule().fill(Color.white).overlay(Capsule().stroke(Theme.navy, lineWidth: 2.5 * k)))
    }
}

/// Warm studio wall: a soft radial glow, a spotlight beam, falling confetti and twinkles.
struct TitleBackdrop: View {
    let scale: CGFloat
    let portrait: Bool

    var body: some View {
        GeometryReader { g in
            ZStack {
                RadialGradient(colors: [Color(red: 1, green: 0.98, blue: 0.91), Color(red: 1, green: 0.94, blue: 0.72), Color(red: 1, green: 0.88, blue: 0.54)],
                               center: UnitPoint(x: portrait ? 0.5 : 0.3, y: 0.35), startRadius: 0, endRadius: max(g.size.width, g.size.height))
                SpotlightBeam()
                    .fill(LinearGradient(colors: [Color.white.opacity(0.65), Color.white.opacity(0)], startPoint: .top, endPoint: .bottom))
                    .frame(width: g.size.width * (portrait ? 0.9 : 0.46), height: g.size.height)
                    .position(x: g.size.width * (portrait ? 0.5 : 0.27), y: g.size.height / 2)
                Rectangle().fill(Color(red: 1, green: 0.91, blue: 0.65).opacity(0.55))
                    .frame(height: g.size.height * 0.15)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                ConfettiView().opacity(0.8)
            }
        }
        .ignoresSafeArea()
    }
}

struct SpotlightBeam: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.34, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.66, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Camera-viewfinder corners, like the frame of a photo being taken.
struct CornerBrackets: View {
    let scale: CGFloat

    var body: some View {
        GeometryReader { g in
            let inset = 26 * scale, arm = 56 * scale
            Path { p in
                for (cx, cy, dx, dy) in [(inset, inset, 1.0, 1.0), (g.size.width - inset, inset, -1.0, 1.0),
                                         (inset, g.size.height - inset, 1.0, -1.0), (g.size.width - inset, g.size.height - inset, -1.0, -1.0)] {
                    p.move(to: CGPoint(x: cx, y: cy + CGFloat(dy) * arm))
                    p.addLine(to: CGPoint(x: cx, y: cy))
                    p.addLine(to: CGPoint(x: cx + CGFloat(dx) * arm, y: cy))
                }
            }
            .stroke(Theme.navy.opacity(0.7), style: StrokeStyle(lineWidth: 7 * scale, lineCap: .round, lineJoin: .round))
        }
        .allowsHitTesting(false)
    }
}

/// "Jom Snap!" in chunky multicolor letters, with a camera lens for the "o".
struct TitleLogo: View {
    let scale: CGFloat
    private let ink = Color(red: 0.23, green: 0.18, blue: 0.29)

    var body: some View {
        VStack(spacing: 6 * scale) {
            // The logo is drawn twice from one layout: first every letter as a white sticker backing, then the
            // colored letters with their dark outline on top. Drawing each letter with its own white border let
            // every letter's border cover the right edge of the letter before it.
            ZStack {
                rows(backing: true)
                rows(backing: false)
            }
            Text("PARTY GAME!")
                .font(Theme.font(20 * scale, .black)).foregroundStyle(ink)
                .padding(.horizontal, 18 * scale).padding(.vertical, 5 * scale)
                .background(Capsule().fill(Color.white).overlay(Capsule().stroke(ink, lineWidth: 4 * scale)))
        }
    }

    private func rows(backing: Bool) -> some View {
        VStack(spacing: -24 * scale) {
            HStack(spacing: 6 * scale) {
                letter("J", Theme.coral, backing)
                lens(backing)
                letter("m", Color(red: 1, green: 0.66, blue: 0.3), backing)
            }
            // A little space between letters so the dark outlines don't touch either.
            HStack(spacing: 5 * scale) {
                letter("S", Theme.sun, backing)
                letter("n", Color(red: 0.44, green: 0.86, blue: 0.55), backing)
                letter("a", Color(red: 0.36, green: 0.88, blue: 1), backing)
                letter("p", Theme.coral, backing)
                letter("!", Color(red: 0.7, green: 0.61, blue: 1), backing)
            }
        }
    }

    @ViewBuilder
    private func letter(_ s: String, _ c: Color, _ backing: Bool) -> some View {
        let text = Text(s).font(Theme.font(128 * scale, .black))
        if backing {
            text.foregroundStyle(Color.white)
                .outlined(.white, width: 4 * scale)
                .outlined(.white, width: 9 * scale)
        } else {
            text.foregroundStyle(c).outlined(ink, width: 4 * scale)
        }
    }

    @ViewBuilder
    private func lens(_ backing: Bool) -> some View {
        Group {
            if backing {
                // The same white border as the letters: 4 for the lens ring plus 9.
                Circle().fill(Color.white).padding(-13 * scale)
            } else {
                Lens(scale: scale)
            }
        }
        .frame(width: 84 * scale, height: 84 * scale)
        .offset(y: 8 * scale)
    }

    private struct Lens: View {
        let scale: CGFloat
        var body: some View {
            ZStack {
                Circle().fill(Color.white)
                Circle().stroke(Color(red: 0.23, green: 0.18, blue: 0.29), lineWidth: 8 * scale)
                Circle().fill(Color(red: 0.17, green: 0.15, blue: 0.31)).padding(16 * scale)
                Circle().fill(Color(red: 0.48, green: 0.36, blue: 1)).padding(29 * scale)
                Circle().fill(Color.white).frame(width: 14 * scale, height: 14 * scale).offset(x: -10 * scale, y: -10 * scale)
            }
        }
    }
}

/// The crew on their podium, bobbing to the beat, with Snappy in front.
struct CrewStage: View {
    let scale: CGFloat
    let time: Double

    var body: some View {
        ZStack {
            Ellipse().fill(Color(red: 0.96, green: 0.9, blue: 1))
                .overlay(Ellipse().stroke(Color(red: 0.89, green: 0.81, blue: 0.91), lineWidth: 4 * scale))
                .frame(width: 500 * scale, height: 92 * scale).offset(y: 120 * scale)
            Ellipse().fill(Color(red: 1, green: 0.98, blue: 0.95))
                .overlay(Ellipse().stroke(Color(red: 0.92, green: 0.86, blue: 0.77), lineWidth: 4 * scale))
                .frame(width: 500 * scale, height: 92 * scale).offset(y: 105 * scale)
            crew("CrewFox", w: 270, h: 270, x: 10, y: -95, phase: 0)
            crew("CrewGreen", w: 215, h: 215, x: -160, y: 0, phase: 1.3)
            crew("CrewPurple", w: 215, h: 215, x: 185, y: 0, phase: 2.6)
            Snappy(size: 150 * scale, mood: .excited, time: time).offset(x: 10 * scale, y: 40 * scale)
        }
        .frame(width: 520 * scale, height: 380 * scale)
    }

    private func crew(_ name: String, w: CGFloat, h: CGFloat, x: CGFloat, y: CGFloat, phase: Double) -> some View {
        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: w * scale, height: h * scale)
            .offset(x: x * scale, y: y * scale - CGFloat(abs(sin(time * 2.4 + phase))) * 8 * scale)
    }
}

/// A taped-on instant photo of the crew.
struct Polaroid: View {
    let characters: [String]
    let tilt: Double
    let scale: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color(red: 0.75, green: 0.9, blue: 1)
                HStack(spacing: -16 * scale) {
                    ForEach(Array(characters.enumerated()), id: \.offset) { _, c in
                        Image(c).resizable().scaledToFit().frame(width: 64 * scale, height: 70 * scale)
                    }
                }
                .offset(y: 12 * scale)
            }
            .frame(width: 104 * scale, height: 94 * scale)
            .clipped()
            .padding([.horizontal, .top], 10 * scale)
            Spacer().frame(height: 36 * scale)
        }
        .background(RoundedRectangle(cornerRadius: 4 * scale).fill(Color.white).shadow(color: .black.opacity(0.15), radius: 4 * scale, y: 4 * scale))
        .overlay(alignment: .top) {
            Rectangle().fill(Color(red: 1, green: 0.98, blue: 0.9).opacity(0.8))
                .frame(width: 30 * scale, height: 18 * scale).rotationEffect(.degrees(-8)).offset(y: -10 * scale)
        }
        .rotationEffect(.degrees(tilt))
        .allowsHitTesting(false)
    }
}

/// The big yellow START button with a "Press to play" tag.
struct StartButton: View {
    let scale: CGFloat
    let time: Double
    let action: () -> Void
    private let ink = Color(red: 0.23, green: 0.18, blue: 0.29)

    var body: some View {
        Button(action: action) {
            HStack(spacing: 18 * scale) {
                Text("START")
                    .font(Theme.font(82 * scale, .black)).foregroundStyle(.white)
                    .outlined(ink, width: 4.5 * scale)
                Snappy(size: 70 * scale, mood: .happy, time: time)
            }
            .frame(width: 420 * scale, height: 160 * scale)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 40 * scale).fill(Color(red: 0.9, green: 0.65, blue: 0.12)).offset(y: 10 * scale)
                    RoundedRectangle(cornerRadius: 40 * scale).fill(Color(red: 1, green: 0.79, blue: 0.24))
                        .overlay(RoundedRectangle(cornerRadius: 40 * scale).stroke(Color.white, lineWidth: 7 * scale))
                    RoundedRectangle(cornerRadius: 28 * scale).fill(Color.white.opacity(0.25))
                        .frame(height: 60 * scale).padding(.horizontal, 20 * scale)
                        .frame(maxHeight: .infinity, alignment: .top).padding(.top, 16 * scale)
                }
            )
            .overlay(alignment: .top) {
                Text("PRESS TO PLAY")
                    .font(Theme.font(20 * scale, .black)).foregroundStyle(ink)
                    .padding(.horizontal, 20 * scale).padding(.vertical, 6 * scale)
                    .background(Capsule().fill(Color.white).overlay(Capsule().stroke(ink, lineWidth: 4 * scale)))
                    .offset(y: -24 * scale)
            }
            // A gentle pulse that peaks at full size, so the big text never scales above 1.
            .scaleEffect(0.975 + 0.025 * CGFloat(sin(time * 3)))
        }
        .buttonStyle(.plain)
    }
}

struct GalleryButton: View {
    let scale: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4 * scale) {
                Snappy(size: 44 * scale, mood: .happy)
                Text("GALLERY")
                    .font(Theme.font(17 * scale, .black)).foregroundStyle(.white)
                    .outlined(Color(red: 0.23, green: 0.18, blue: 0.29), width: 2 * scale)
            }
            .frame(width: 116 * scale, height: 90 * scale)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 20 * scale).fill(Color(red: 0.9, green: 0.65, blue: 0.12)).offset(y: 5 * scale)
                    RoundedRectangle(cornerRadius: 20 * scale).fill(Color(red: 1, green: 0.83, blue: 0.36))
                        .overlay(RoundedRectangle(cornerRadius: 20 * scale).stroke(Color.white, lineWidth: 5 * scale))
                }
            )
        }
        .buttonStyle(.plain)
    }
}

/// A saved player's round picture, with an optional crown for #1 priority.
struct ProfileBubble: View {
    let profile: Profile
    let size: CGFloat
    var crown = false
    var opacity: Double = 1

    var body: some View {
        ZStack {
            // Decoded once by the store. A tiny picture would only show as a blur, so the colour and
            // initial stand in for it.
            if let img = ProfileStore.shared.image(for: profile), img.width >= 128 {
                Image(decorative: img, scale: 1).resizable().interpolation(.high).scaledToFill().opacity(opacity)
            } else {
                profile.color.opacity(0.6)
                Text(String(profile.name.prefix(1))).font(Theme.font(size * 0.5, .black)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(profile.color, lineWidth: max(3, size * 0.07)))
        .overlay(alignment: .top) {
            if crown {
                Image(systemName: "crown.fill").font(.system(size: size * 0.36, weight: .black))
                    .foregroundStyle(Theme.sun).shadow(color: Theme.navy.opacity(0.6), radius: 0, x: 0, y: 2)
                    .offset(y: -size * 0.36)
            }
        }
    }
}

/// Faint board-game dots behind the menu.
struct BoardDots: View {
    var body: some View {
        Canvas { ctx, sz in
            let step: CGFloat = max(24, sz.width / 22)
            var y: CGFloat = step / 2
            var row = 0
            while y < sz.height {
                var x: CGFloat = row % 2 == 0 ? step / 2 : step
                while x < sz.width {
                    let r = step * 0.12
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)), with: .color(.white))
                    x += step
                }
                y += step * 0.866
                row += 1
            }
        }
    }
}

// MARK: - How to play (before each game)

struct ModeIntroCard: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize
    @Environment(\.portraitLayout) private var portrait

    private var kind: ModeKind { engine.mode.kind }

    var body: some View {
        ZStack {
            LinearGradient(colors: kind.colors.map { $0.opacity(0.92) }, startPoint: .topLeading, endPoint: .bottomTrailing)
            SunburstView().opacity(0.6)
            let layout = portrait ? AnyLayout(VStackLayout(spacing: 22 * scale)) : AnyLayout(HStackLayout(alignment: .center, spacing: 36 * scale))
            layout {
                howTo
                readyPanel
            }
            .padding(30 * scale)
        }
    }

    private var howTo: some View {
        VStack(alignment: .leading, spacing: 14 * scale) {
            HStack(spacing: 14 * scale) {
                Image(kind.art)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(12 * scale)
                    .frame(width: 100 * scale, height: 100 * scale)
                    .background(Circle().fill(LinearGradient(colors: kind.colors, startPoint: .top, endPoint: .bottom))
                        .overlay(Circle().stroke(Color.white, lineWidth: 6 * scale)))
                    .rotationEffect(.degrees(sin(engine.elapsed * 4) * 6))
                VStack(alignment: .leading, spacing: 2 * scale) {
                    if engine.isParty {
                        Text("PARTY · GAME \(engine.partyIndex + 1) OF \(engine.partyQueue.count)")
                            .font(Theme.font(18 * scale, .black)).foregroundStyle(Theme.coral)
                    }
                    Text(kind.title).font(Theme.font(48 * scale, .black)).foregroundStyle(Theme.navy)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    if engine.stage.kind == kind {
                        Text("Stage \(engine.stage.number): \(engine.stage.title)").font(Theme.font(22 * scale, .heavy)).foregroundStyle(Theme.navy.opacity(0.7))
                        Text(engine.stage.twist).font(Theme.font(20 * scale, .black)).foregroundStyle(Theme.coral)
                    }
                }
            }
            Text("HOW TO PLAY").font(Theme.font(18 * scale, .black)).foregroundStyle(Theme.navy.opacity(0.5))
            step(1, kind.howTo, icon: "figure.wave")
            step(2, kind.scoring, icon: "star.fill")
            step(3, "Crown player: cross arms 2 s to pause · T-pose skips", icon: "crown.fill")
        }
        .padding(28 * scale)
        .frame(maxWidth: 640 * scale, alignment: .leading)
        .partyCard(radius: 34 * scale, scale: scale)
        .overlay(alignment: .topTrailing) {
            Snappy(size: 110 * scale, mood: .happy, time: engine.clock)
                .offset(x: 30 * scale, y: -60 * scale)
        }
    }

    private func step(_ n: Int, _ text: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 12 * scale) {
            Text("\(n)")
                .font(Theme.font(22 * scale, .black)).foregroundStyle(.white)
                .frame(width: 38 * scale, height: 38 * scale)
                .background(Circle().fill(kind.colors.first ?? Theme.coral))
            Text(text)
                .font(Theme.font(24 * scale, .heavy)).foregroundStyle(Theme.navy)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var readyPanel: some View {
        let left = max(0, Int(ceil(engine.phaseDuration - engine.elapsed)))
        return VStack(spacing: 16 * scale) {
            PillBanner(text: "Ready?", size: 46 * scale, fill: Theme.sky)
            Text("Raise both hands!").font(Theme.font(24 * scale, .heavy)).foregroundStyle(.white).outlined(Theme.navy.opacity(0.5))
            let cols = Array(repeating: GridItem(.fixed(150 * scale), spacing: 14 * scale), count: 2)
            LazyVGrid(columns: cols, spacing: 14 * scale) {
                ForEach(engine.activePlayers) { p in
                    let ready = engine.introReady.contains(p.id)
                    VStack(spacing: 6 * scale) {
                        AvatarView(player: p, size: 76 * scale)
                            .overlay(alignment: .bottomTrailing) {
                                if ready {
                                    Image(systemName: "checkmark.circle.fill").font(.system(size: 30 * scale))
                                        .foregroundStyle(.white, Theme.mint).transition(.scale)
                                }
                            }
                        Text(ready ? "READY!" : p.name)
                            .font(Theme.font(20 * scale, .black)).lineLimit(1).minimumScaleFactor(0.6)
                            .foregroundStyle(ready ? Theme.mint : Theme.navy)
                    }
                    .padding(10 * scale)
                    .frame(width: 150 * scale)
                    .partyCard(p.color, radius: 22 * scale, scale: scale * 0.7)
                    .scaleEffect(ready ? 1 : 0.94)
                    .animation(Theme.bounce, value: ready)
                }
            }
            Text("Starting in \(left)…").font(Theme.font(20 * scale, .heavy)).foregroundStyle(.white).outlined(Theme.navy.opacity(0.5))
        }
    }
}
