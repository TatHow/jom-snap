import SwiftUI

// MARK: - Shapes

struct TargetView: View {
    let label: String
    let symbol: String
    let color: Color
    let solid: Bool
    let radius: CGFloat
    let scale: CGFloat
    let t: Double

    var body: some View {
        let wobble = solid ? 1 + 0.06 * CGFloat(sin(t * 6)) : 1
        VStack(spacing: 4 * scale) {
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color.white.opacity(solid ? 0.55 : 0.15), color.opacity(solid ? 0.75 : 0.2)],
                                         center: .topLeading, startRadius: 0, endRadius: radius * 2))
                Circle()
                    .stroke(Color.white, style: StrokeStyle(lineWidth: max(3, radius * 0.09), dash: solid ? [] : [10, 8]))
                Image(systemName: symbol)
                    .font(.system(size: radius * 0.8, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: Theme.navy.opacity(0.5), radius: 0, x: 0, y: 2)
            }
            .frame(width: radius * 2, height: radius * 2)
            .scaleEffect(wobble)
            .shadow(color: color.opacity(0.8), radius: solid ? 12 : 0)
            Text(label)
                .font(Theme.font(max(12, 20 * scale), .black))
                .foregroundStyle(Theme.navy)
                .padding(.horizontal, 10 * scale).padding(.vertical, 3 * scale)
                .background(Capsule().fill(Color.white).overlay(Capsule().stroke(color, lineWidth: 3 * scale)))
                .fixedSize()
        }
        .opacity(solid ? 1 : 0.85)
    }
}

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
                Text("Raise both hands to carry on")
                    .font(Theme.font(28 * scale, .heavy)).foregroundStyle(.white).outlined(Theme.navy.opacity(0.5))
            }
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
                    LightMeter(level: engine.lightLevel, scale: scale)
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
                            Text(p.isReady ? "Ready!" : p.name)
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

struct MenuOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            Theme.sky.opacity(0.55).allowsHitTesting(false)
            VStack(spacing: 8 * scale) {
                PillBanner(text: engine.showingStages ? "Box Dodge: pick a stage!" : "Pick a game!", size: 46 * scale)
                Text(engine.showingStages ? "Point and hold to pick · T-pose to go back" : "Raise a hand to point · hold still to pick")
                    .font(Theme.font(22 * scale, .heavy)).foregroundStyle(.white).outlined(Theme.navy.opacity(0.5))
            }
            .frame(width: size.width)
            .padding(.top, size.height * 0.06)

            if engine.showingStages {
                ForEach(Array(BoxStage.allCases.enumerated()), id: \.element) { i, stage in
                    let r = MenuLayout.rect(i, count: BoxStage.allCases.count)
                    let hovered = engine.menuHover == i
                    StageTile(stage: stage, scale: scale, hovered: hovered, progress: hovered ? engine.menuHoverProgress : 0, time: engine.clock)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                        .onTapGesture { engine.pick(stage: stage) }
                }
                Text("◀ Back")
                    .font(Theme.font(22 * scale, .black)).foregroundStyle(Theme.navy)
                    .padding(.horizontal, 18 * scale).padding(.vertical, 8 * scale)
                    .partyCard(radius: 22 * scale, scale: scale * 0.6)
                    .position(x: 90 * scale, y: size.height - 40 * scale)
                    .onTapGesture { engine.closeStages() }
            } else {
                ForEach(Array(ModeKind.allCases.enumerated()), id: \.element) { i, kind in
                    let r = MenuLayout.rect(i)
                    let hovered = engine.menuHover == i
                    GameTile(kind: kind, scale: scale, hovered: hovered, progress: hovered ? engine.menuHoverProgress : 0)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                        .onTapGesture {
                            if kind == .boxDodge { engine.openStages() } else { engine.startMatch(kind) }
                        }
                }
            }

            if let c = engine.menuCursor {
                let color = engine.menuOwner.map(PlayerPalette.color) ?? .white
                Image(systemName: "hand.point.up.left.fill")
                    .font(.system(size: 56 * scale, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(color: color, radius: 10)
                    .background(Circle().fill(color.opacity(0.6)).frame(width: 90 * scale, height: 90 * scale))
                    .position(x: c.x * size.width, y: c.y * size.height)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(Theme.bounce, value: engine.menuHover)
        .animation(Theme.bounce, value: engine.showingStages)
    }
}

struct StageTile: View {
    let stage: BoxStage
    let scale: CGFloat
    let hovered: Bool
    let progress: Double
    let time: Double

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 34 * scale)
        VStack(spacing: 10 * scale) {
            Text("Stage \(stage.rawValue + 1)")
                .font(Theme.font(20 * scale, .black)).foregroundStyle(Theme.navy)
                .padding(.horizontal, 14 * scale).padding(.vertical, 4 * scale)
                .background(Capsule().fill(Color.white))
            HStack(spacing: 8 * scale) {
                ForEach(0..<2, id: \.self) { i in
                    BoxCharacter(look: BoxLook(theme: stage.theme, variant: i), solid: true, time: time)
                        .frame(width: 70 * scale, height: 80 * scale)
                        .offset(y: CGFloat(sin(time * 3 + Double(i) * 1.7)) * 8 * scale)
                }
            }
            .padding(.top, 26 * scale)
            Text(stage.title)
                .font(Theme.font(32 * scale, .black)).foregroundStyle(.white)
                .outlined(Theme.navy.opacity(0.45), width: 2 * scale)
            Text(String(repeating: "★", count: stage.stars) + String(repeating: "☆", count: 4 - stage.stars))
                .font(Theme.font(26 * scale, .black)).foregroundStyle(Theme.sun)
                .outlined(Theme.navy.opacity(0.4), width: 1)
            Text(stage.blurb)
                .font(Theme.font(17 * scale, .bold)).foregroundStyle(.white.opacity(0.95))
                .multilineTextAlignment(.center).padding(.horizontal, 12 * scale)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(LinearGradient(colors: stage.colors, startPoint: .top, endPoint: .bottom)))
        .overlay(shape.stroke(Color.white, lineWidth: 7 * scale))
        .overlay(shape.trim(from: 0, to: progress).stroke(Theme.sun, style: StrokeStyle(lineWidth: 14 * scale, lineCap: .round)))
        .shadow(color: Theme.navy.opacity(0.45), radius: 0, x: 0, y: 9 * scale)
        .scaleEffect(hovered ? 1.06 : 1)
        .rotationEffect(.degrees(hovered ? -1.5 : 0))
    }
}

struct GameTile: View {
    let kind: ModeKind
    let scale: CGFloat
    let hovered: Bool
    let progress: Double

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 40 * scale)
        VStack(spacing: 14 * scale) {
            Image(systemName: kind.symbol)
                .font(.system(size: 90 * scale, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 170 * scale, height: 170 * scale)
                .background(Circle().fill(Color.white.opacity(0.22)))
            Text(kind.title)
                .font(Theme.font(48 * scale, .black))
                .foregroundStyle(.white)
                .outlined(Theme.navy.opacity(0.45), width: 2 * scale)
            Text(kind.howTo)
                .font(Theme.font(20 * scale, .bold))
                .foregroundStyle(.white.opacity(0.95))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24 * scale)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(LinearGradient(colors: kind.colors, startPoint: .top, endPoint: .bottom)))
        .overlay(shape.stroke(Color.white, lineWidth: 8 * scale))
        .overlay(shape.trim(from: 0, to: progress).stroke(Theme.sun, style: StrokeStyle(lineWidth: 16 * scale, lineCap: .round)))
        .shadow(color: Theme.navy.opacity(0.45), radius: 0, x: 0, y: 10 * scale)
        .scaleEffect(hovered ? 1.06 : 1)
        .rotationEffect(.degrees(hovered ? -1.5 : 0))
    }
}

struct ModeIntroCard: View {
    let kind: ModeKind
    let stage: BoxStage?
    let scale: CGFloat
    let elapsed: Double

    var body: some View {
        VStack(spacing: 18 * scale) {
            Image(systemName: kind.symbol)
                .font(.system(size: 80 * scale, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 160 * scale, height: 160 * scale)
                .background(Circle().fill(LinearGradient(colors: kind.colors, startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().stroke(Color.white, lineWidth: 8 * scale)))
                .rotationEffect(.degrees(sin(elapsed * 4) * 6))
            PillBanner(text: kind.title, size: 64 * scale, fill: LinearGradient(colors: kind.colors, startPoint: .leading, endPoint: .trailing))
            if let stage {
                HStack(spacing: 10 * scale) {
                    Text(stage.title).font(Theme.font(30 * scale, .black))
                    Text(String(repeating: "★", count: stage.stars)).font(Theme.font(26 * scale, .black)).foregroundStyle(Theme.sun)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20 * scale).padding(.vertical, 6 * scale)
                .background(Capsule().fill(LinearGradient(colors: stage.colors, startPoint: .leading, endPoint: .trailing)))
            }
            Text(kind.howTo)
                .font(Theme.font(28 * scale, .heavy))
                .foregroundStyle(Theme.navy)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 820 * scale)
                .padding(.horizontal, 30 * scale).padding(.vertical, 16 * scale)
                .partyCard(radius: 28 * scale, scale: scale)
            HStack(spacing: 12 * scale) {
                chip(kind.scoring, icon: "star.fill")
                chip("Hands on head: pause", icon: "pause.fill")
                chip("T-pose: skip", icon: "figure.arms.open")
            }
        }
    }

    private func chip(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(Theme.font(17 * scale, .heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 14 * scale).padding(.vertical, 8 * scale)
            .background(Capsule().fill(Theme.navy.opacity(0.75)))
    }
}

struct ScoreboardOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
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
                    .frame(width: 780 * scale)
                }
            }
        }
    }
}

struct ResultsOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat

    var body: some View {
        ZStack {
            ConfettiView()
            VStack(spacing: 12 * scale) {
                if let id = engine.scoreboardOrder.first, let w = engine.players.first(where: { $0.id == id }) {
                    ZStack(alignment: .top) {
                        AvatarView(player: w, size: 150 * scale)
                            .padding(.top, 40 * scale)
                        Text("👑").font(.system(size: 64 * scale)).rotationEffect(.degrees(-12))
                    }
                    PillBanner(text: "\(w.name) wins!", size: 60 * scale)
                }
                HStack(spacing: 18 * scale) {
                    ForEach(Array(engine.scoreboardOrder.enumerated()), id: \.element) { rank, id in
                        if let p = engine.players.first(where: { $0.id == id }) {
                            VStack(spacing: 4 * scale) {
                                Text("#\(rank + 1)").font(Theme.font(20 * scale, .black)).foregroundStyle(Theme.navy)
                                AvatarView(player: p, size: 60 * scale)
                                Text("\(p.score)").font(Theme.font(28 * scale, .black)).foregroundStyle(p.color)
                                    .outlined(Theme.navy.opacity(0.4), width: 1)
                            }
                            .padding(10 * scale)
                            .partyCard(p.color, radius: 22 * scale, scale: scale * 0.7)
                        }
                    }
                }
                if !engine.snapshots.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12 * scale) {
                            ForEach(engine.snapshots.suffix(6)) { s in
                                SnapshotCard(snapshot: s, players: engine.players, settings: engine.settings)
                                    .frame(width: 200 * scale, height: 112 * scale)
                                    .clipShape(RoundedRectangle(cornerRadius: 14 * scale))
                                    .overlay(RoundedRectangle(cornerRadius: 14 * scale).stroke(Color.white, lineWidth: 4 * scale))
                                    .rotationEffect(.degrees(Double(s.id.hashValue % 5) - 2))
                            }
                        }
                        .padding(8 * scale)
                    }
                    .frame(maxWidth: 1400 * scale, maxHeight: 132 * scale)
                }
                PillBanner(text: "Raise both hands for the game menu", size: 26 * scale, fill: Theme.sky)
            }
            .padding(20 * scale)
        }
    }
}
