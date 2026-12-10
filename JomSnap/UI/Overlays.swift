import SwiftUI

// MARK: - Shapes

// MARK: - Cards and screens

struct MessageCard: View {
    let scale: CGFloat
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 16 * scale) {
            Text(title).font(Theme.font(44 * scale, .black))
            Text(text).font(Theme.font(24 * scale, .semibold)).multilineTextAlignment(.center)
        }
        .foregroundStyle(Theme.navy)
        .padding(40 * scale)
        .partyCard(radius: 30 * scale, scale: scale)
        .frame(maxWidth: 1000 * scale)
    }
}

struct PausedOverlay: View {
    var by: String?
    let scale: CGFloat

    var body: some View {
        ZStack {
            Theme.sky.opacity(0.85)
            VStack(spacing: 18 * scale) {
                Image(systemName: "pause.fill")
                    .font(.system(size: 70 * scale, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 150 * scale, height: 150 * scale)
                    .background(Circle().fill(Theme.coral).overlay(Circle().stroke(Color.white, lineWidth: 8 * scale)))
                PillBanner(text: "Paused", size: 60 * scale)
                if let by {
                    Text("Paused by \(by)")
                        .font(Theme.font(30 * scale, .black)).foregroundStyle(Theme.navy)
                        .padding(.horizontal, 20 * scale).padding(.vertical, 8 * scale)
                        .background(Capsule().fill(Color.white))
                }
                Text("Raise both hands to carry on")
                    .font(Theme.font(28 * scale, .heavy)).foregroundStyle(.white).outlined(Theme.navy.opacity(0.5))
            }
        }
    }
}

/// Shows while the main player holds the pause sign, so nobody is surprised when the game stops,
/// and the person doing it by accident sees it in time to drop their arms.
struct PausingMeter: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat

    var body: some View {
        let prog = engine.pauseProgress
        if prog > 0.05, let host = engine.mainPlayer {
            VStack {
                HStack(spacing: 12 * scale) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(0.35), lineWidth: 7 * scale)
                        Circle().trim(from: 0, to: prog)
                            .stroke(Theme.coral, style: StrokeStyle(lineWidth: 7 * scale, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: "pause.fill")
                            .font(.system(size: 20 * scale, weight: .black)).foregroundStyle(.white)
                    }
                    .frame(width: 48 * scale, height: 48 * scale)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Pausing...")
                            .font(Theme.font(26 * scale, .black)).foregroundStyle(.white)
                        Text("\(host.name) is crossing arms. Drop them to keep playing.")
                            .font(Theme.font(16 * scale, .heavy)).foregroundStyle(.white.opacity(0.9))
                    }
                }
                .padding(.horizontal, 22 * scale).padding(.vertical, 12 * scale)
                .background(Capsule().fill(Theme.navy.opacity(0.85)).overlay(Capsule().stroke(Theme.coral, lineWidth: 4 * scale)))
                .padding(.top, 110 * scale)
                Spacer()
            }
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }
}

struct SetupOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat

    var body: some View {
        ZStack {
            GeometryReader { g in
                // Floor guide: where to stand.
                Path { p in
                    let w = g.size.width, h = g.size.height
                    p.move(to: CGPoint(x: w * 0.28, y: h * 0.84))
                    p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.84))
                    p.addLine(to: CGPoint(x: w * 0.92, y: h))
                    p.addLine(to: CGPoint(x: w * 0.08, y: h))
                    p.closeSubpath()
                }
                .fill(LinearGradient(colors: [Theme.mint.opacity(0.05), Theme.mint.opacity(0.35)], startPoint: .top, endPoint: .bottom))
            }
            .allowsHitTesting(false)

            VStack(spacing: 12 * scale) {
                HStack(alignment: .center) {
                    LogoView(size: 60 * scale)
                    Spacer()
                    Snappy(size: 90 * scale, mood: engine.players.isEmpty ? .happy : .excited, time: engine.clock)
                }
                Text(engine.hint)
                    .font(Theme.font(28 * scale, .black))
                    .foregroundStyle(Theme.navy)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 26 * scale).padding(.vertical, 12 * scale)
                    .partyCard(Theme.sun, radius: 30 * scale, scale: scale)
                    .id(engine.hint)
                    .transition(.scale.combined(with: .opacity))
                if let d = engine.readyDeadline {
                    PillBanner(text: "Starting in \(max(0, Int(ceil(d - engine.clock))))", size: 28 * scale, fill: Theme.sky)
                }
                Spacer()
                HStack(spacing: 18 * scale) {
                    ForEach(engine.players) { p in
                        VStack(spacing: 6 * scale) {
                            AvatarView(player: p, size: 92 * scale)
                                .overlay(alignment: .bottomTrailing) {
                                    if p.isReady {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 34 * scale))
                                            .foregroundStyle(.white, Theme.mint)
                                            .transition(.scale)
                                    }
                                }
                            Text(p.isReady ? (p.profileName.map { "\($0) ✓" } ?? "Ready!") : p.name)
                                .font(Theme.font(22 * scale, .black))
                                .foregroundStyle(p.isReady ? Theme.mint : Theme.navy)
                        }
                        .padding(12 * scale)
                        .partyCard(p.color, radius: 24 * scale, scale: scale)
                        .scaleEffect(p.isReady ? 1.08 : 1)
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.bottom, 14 * scale)
            }
            .padding(.horizontal, 30 * scale).padding(.vertical, 18 * scale)
            .animation(Theme.bounce, value: engine.players.map(\.isReady))
            .animation(Theme.bounce, value: engine.players.count)
            .animation(Theme.bounce, value: engine.hint)
        }
    }
}

struct LogoView: View {
    let size: CGFloat

    var body: some View {
        HStack(spacing: size * 0.15) {
            Image(systemName: "camera.aperture")
                .font(.system(size: size * 0.7, weight: .black))
                .foregroundStyle(.white)
                .frame(width: size * 1.1, height: size * 1.1)
                .background(Circle().fill(Theme.party).overlay(Circle().stroke(Color.white, lineWidth: size * 0.07)))
            Text("Jom Snap!")
                .font(Theme.font(size, .black))
                .foregroundStyle(LinearGradient(colors: [Theme.sun, .white], startPoint: .top, endPoint: .bottom))
                .outlined(Theme.navy, width: max(1.5, size / 22))
                .rotationEffect(.degrees(-3))
        }
    }
}

struct LightMeter: View {
    let level: Double
    let scale: CGFloat

    var body: some View {
        let ok = level >= 0.14
        HStack(spacing: 8 * scale) {
            Image(systemName: ok ? "sun.max.fill" : "moon.fill").foregroundStyle(ok ? Theme.sun : Theme.coral)
            ChunkyBar(value: min(1, level / 0.5), width: 110 * scale, height: 20 * scale)
        }
        .font(.system(size: 22 * scale, weight: .bold))
        .padding(.horizontal, 14 * scale).padding(.vertical, 8 * scale)
        .partyCard(radius: 24 * scale, scale: scale * 0.6)
    }
}

struct StageTile: View {
    let stage: BoxStage
    let earned: Int
    let scale: CGFloat
    let hovered: Bool
    let progress: Double
    let time: Double

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 30 * scale)
        VStack(spacing: 6 * scale) {
            Text("Stage \(stage.number)")
                .font(Theme.font(16 * scale, .black)).foregroundStyle(Theme.navy)
                .padding(.horizontal, 12 * scale).padding(.vertical, 2 * scale)
                .background(Capsule().fill(Color.white))
                .padding(.top, 10 * scale)
            HStack(spacing: 6 * scale) {
                ForEach(0..<2, id: \.self) { i in
                    BoxCharacter(look: BoxLook(theme: stage.theme, variant: i), solid: true, time: time)
                        .frame(width: 54 * scale, height: 60 * scale)
                        .offset(y: hovered ? CGFloat(sin(time * 4 + Double(i) * 1.7)) * 6 * scale : 0)
                }
            }
            .padding(.top, 20 * scale)
            Spacer(minLength: 0)
            Text(stage.title)
                .font(Theme.font(20 * scale, .black)).foregroundStyle(.white)
                .outlined(Theme.navy.opacity(0.5), width: 1.5 * scale)
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.horizontal, 6 * scale)
            HStack(spacing: 2 * scale) {
                ForEach(0..<3, id: \.self) { k in
                    Image(systemName: "star.fill")
                        .foregroundStyle(k < earned ? Theme.sun : Color.white.opacity(0.4))
                }
            }
            .font(.system(size: 20 * scale, weight: .black))
            .padding(.bottom, 12 * scale)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(LinearGradient(colors: stage.colors, startPoint: .top, endPoint: .bottom)))
        .overlay(shape.stroke(Color.white, lineWidth: 6 * scale))
        .overlay(shape.trim(from: 0, to: progress).stroke(Theme.sun, style: StrokeStyle(lineWidth: 12 * scale, lineCap: .round)))
        .shadow(color: Theme.navy.opacity(0.45), radius: 0, x: 0, y: 8 * scale)
        .scaleEffect(hovered ? 1.06 : 1)
        .rotationEffect(.degrees(hovered ? -1.5 : 0))
    }
}

struct ScoreboardOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    var maxWidth: CGFloat = .infinity
    let title: String

    private let medals = ["🥇", "🥈", "🥉", "🎈"]

    var body: some View {
        VStack(spacing: 14 * scale) {
            PillBanner(text: title, size: 40 * scale, fill: Theme.sky)
            ForEach(Array(engine.scoreboardOrder.enumerated()), id: \.element) { rank, id in
                if let p = engine.players.first(where: { $0.id == id }) {
                    HStack(spacing: 16 * scale) {
                        Text(medals[min(rank, medals.count - 1)]).font(.system(size: 40 * scale))
                        AvatarView(player: p, size: 68 * scale)
                        Text(p.name).font(Theme.font(32 * scale, .black)).foregroundStyle(Theme.navy)
                        if p.doubleBonusNext {
                            Label("x2 next!", systemImage: "flame.fill")
                                .font(Theme.font(18 * scale, .black)).foregroundStyle(.white)
                                .padding(.horizontal, 10 * scale).padding(.vertical, 4 * scale)
                                .background(Capsule().fill(Color.orange))
                        }
                        Spacer()
                        if p.lastDelta != 0 {
                            Text(p.lastDelta > 0 ? "+\(p.lastDelta)" : "\(p.lastDelta)")
                                .font(Theme.font(26 * scale, .black))
                                .foregroundStyle(p.lastDelta > 0 ? Theme.mint : Theme.coral)
                        }
                        Text("\(p.score)")
                            .font(Theme.font(42 * scale, .black))
                            .foregroundStyle(.white)
                            .frame(minWidth: 100 * scale)
                            .padding(.vertical, 4 * scale)
                            .background(Capsule().fill(p.color))
                    }
                    .padding(.horizontal, 22 * scale).padding(.vertical, 8 * scale)
                    .partyCard(p.color, radius: 26 * scale, scale: scale)
                    .frame(width: min(780 * scale, maxWidth))
                }
            }
        }
    }
}

struct ResultsOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    @Environment(\.portraitLayout) private var portrait

    private var ranked: [Player] { engine.scoreboardOrder.compactMap { id in engine.players.first { $0.id == id } } }

    var body: some View {
        ZStack {
            Theme.sky
            SunburstView()
            ConfettiView()
            // Snapshot polaroids
            let snaps = Array(engine.snapshots.suffix(portrait ? 2 : 4))
            ForEach(Array(snaps.enumerated()), id: \.element.id) { k, s in
                SnapshotCard(snapshot: s, players: engine.players, settings: engine.settings)
                    .frame(width: 200 * scale, height: 112 * scale)
                    .clipShape(RoundedRectangle(cornerRadius: 8 * scale))
                    .padding(7 * scale)
                    .background(RoundedRectangle(cornerRadius: 12 * scale).fill(Color.white))
                    .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: 6 * scale)
                    .rotationEffect(.degrees([-5.0, 4, 5, -4][k % 4]))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: (portrait ? k == 0 : k < 2) ? .leading : .trailing)
                    .padding(.horizontal, 40 * scale)
                    .offset(y: (portrait ? -420 : (k % 2 == 0 ? -60 : 110)) * scale)
            }
            VStack(spacing: 10 * scale) {
                if let w = ranked.first {
                    Text("👑").font(.system(size: 64 * scale)).rotationEffect(.degrees(-10))
                    PillBanner(text: "\(w.name) wins!", size: 58 * scale)
                }
                if let stars = engine.lastStars {
                    HStack(spacing: 6 * scale) {
                        ForEach(0..<3, id: \.self) { k in
                            Image(systemName: "star.fill").foregroundStyle(k < stars ? Theme.sun : Color.white.opacity(0.35))
                        }
                        Text("Stage \(engine.stage.number) cleared!").foregroundStyle(Theme.sun)
                    }
                    .font(Theme.font(30 * scale, .black))
                    .outlined(Theme.navy, width: 2)
                }
                Spacer()
                // Podium: 2nd, 1st, 3rd, 4th
                HStack(alignment: .bottom, spacing: 14 * scale) {
                    ForEach(podiumOrder, id: \.player.id) { slot in
                        let rank = slot.rank
                        let p = slot.player
                        VStack(spacing: 8 * scale) {
                            AvatarView(player: p, size: (rank == 0 ? 96 : 76) * scale)
                            VStack(spacing: 0) {
                                Text("\(p.score)").font(Theme.font(40 * scale, .black))
                                Text(["1st", "2nd", "3rd", "4th"][rank]).font(Theme.font(20 * scale, .black))
                            }
                            .foregroundStyle(.white)
                            .outlined(Theme.navy.opacity(0.5), width: 1.5)
                            .padding(.top, 10 * scale)
                            .frame(width: 160 * scale, height: [200, 150, 110, 80][rank] * scale, alignment: .top)
                            .background(UnevenRoundedRectangle(topLeadingRadius: 22 * scale, topTrailingRadius: 22 * scale).fill(p.color))
                            .overlay(UnevenRoundedRectangle(topLeadingRadius: 22 * scale, topTrailingRadius: 22 * scale)
                                .stroke(Color.white, lineWidth: 6 * scale))
                        }
                    }
                }
            }
            .padding(.top, 24 * scale)
            PillBanner(text: engine.mode.kind == .boxDodge && !engine.isParty && engine.nextStage != nil ? "Both hands up: next stage" : "Both hands up: game menu",
                       size: 22 * scale, fill: Theme.sky)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: portrait ? .bottom : .bottomTrailing)
                .padding(.trailing, portrait ? 0 : 40 * scale).padding(.bottom, portrait ? 40 * scale : 160 * scale)
        }
    }

    private struct Slot { let rank: Int; let player: Player }

    private var podiumOrder: [Slot] {
        let r = ranked
        var order: [Slot] = []
        if r.count > 1 { order.append(Slot(rank: 1, player: r[1])) }
        if let first = r.first { order.append(Slot(rank: 0, player: first)) }
        if r.count > 2 { order.append(Slot(rank: 2, player: r[2])) }
        if r.count > 3 { order.append(Slot(rank: 3, player: r[3])) }
        return order
    }
}
