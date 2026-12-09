import SwiftUI

/// The game as shown on the TV (or on the phone when no TV is connected). Fills any screen shape.
struct GameScreenView: View {
    @ObservedObject var engine: GameEngine
    var isTV: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                GameCanvas(engine: engine, size: geo.size)
            }
            .clipped()
        }
        .ignoresSafeArea()
        .statusBarHidden()
    }
}

struct GameCanvas: View {
    @ObservedObject var engine: GameEngine
    let size: CGSize

    /// UI scale so text and panels fit whatever the screen shape is.
    private var scale: CGFloat { max(0.3, min(size.width / 1280, size.height / 720)) }
    /// The 16:9 camera world, scaled to fill the screen (edges may be cropped).
    private var world: CGSize {
        let k = max(size.width / 16, size.height / 9)
        return CGSize(width: 16 * k, height: 9 * k)
    }
    private var frozen: Bool { engine.phase == .snapshot || engine.phase == .reveal }

    var body: some View {
        ZStack {
            ZStack {
                background
                shapesLayer
                overlayCanvas
                if engine.phase == .reveal, let snap = engine.snapshot { revealLabels(snap) }
            }
            .frame(width: world.width, height: world.height)
            .position(x: size.width / 2, y: size.height / 2)
            .frame(width: size.width, height: size.height)
            .clipped()
            hud
            phaseOverlay
            if engine.isPaused { PausedOverlay(scale: scale) }
            Color.white.opacity(engine.flash).allowsHitTesting(false)
            if let toast = engine.toast {
                Text(toast)
                    .font(.system(size: 34 * scale, weight: .heavy, design: .rounded))
                    .padding(.horizontal, 24 * scale).padding(.vertical, 12 * scale)
                    .background(Capsule().fill(Color.black.opacity(0.7)))
                    .foregroundStyle(.white)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 30 * scale)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    @ViewBuilder private var background: some View {
        if let img = (frozen ? engine.snapshot?.image : nil) ?? engine.liveFrame {
            Image(decorative: img, scale: 1)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: world.width, height: world.height)
                .clipped()
                .saturation(engine.phase == .setup || engine.phase == .results ? 0.85 : 1)
                .overlay(Color.black.opacity(engine.phase == .results || engine.phase == .scoreboard || engine.phase == .modeIntro ? 0.55 : 0.1))
        } else {
            LinearGradient(colors: [Color(red: 1, green: 0.25, blue: 0.55), Color(red: 1, green: 0.62, blue: 0.15)],
                           startPoint: .top, endPoint: .bottom)
        }
    }

    /// Shapes for the current beat. Drawn as SwiftUI views so they update every frame.
    private var shapeItems: [DrawItem] {
        switch engine.phase {
        case .telegraph, .live: return engine.items
        case .snapshot, .reveal: return engine.snapshot?.items ?? []
        default: return []
        }
    }

    private var shapesLayer: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(shapeItems.enumerated()), id: \.offset) { _, item in
                switch item {
                case let .box(r, solid, alpha):
                    BoxView(solid: solid, alpha: alpha, durian: engine.settings.durianSkin, scale: scale)
                        .frame(width: r.width * world.width, height: r.height * world.height)
                        .position(x: r.midX * world.width, y: r.midY * world.height)
                }
            }
        }
        .frame(width: world.width, height: world.height)
        .allowsHitTesting(false)
    }

    private var overlayCanvas: some View {
        let engine = self.engine
        return TimelineView(.animation) { _ in
            Canvas { ctx, sz in
                switch engine.phase {
                case .setup:
                    for p in engine.players {
                        guard let pose = p.pose else { continue }
                        let prog = p.isReady ? 1 : engine.holdProgress(.handsUp, player: p.id, hold: 1.0)
                        SceneDrawer.drawRing(pose, color: p.color, progress: prog, in: &ctx, size: sz)
                        SceneDrawer.drawSkeleton(pose, color: p.color, lineWidth: 3, in: &ctx, size: sz)
                    }
                case .telegraph, .live:
                    for p in engine.activePlayers {
                        guard let pose = p.pose else { continue }
                        SceneDrawer.drawSkeleton(pose, color: p.color, lineWidth: 4, in: &ctx, size: sz)
                    }
                case .snapshot, .reveal:
                    if let snap = engine.snapshot {
                        for (id, pose) in snap.poses {
                            SceneDrawer.drawSkeleton(pose, color: PlayerPalette.color(id), lineWidth: 3, in: &ctx, size: sz)
                            if let r = snap.results[id] {
                                SceneDrawer.drawGlows(r.goodPoints, color: .green, radius: 9, in: &ctx, size: sz)
                                SceneDrawer.drawGlows(r.hitPoints, color: .red, radius: 15, in: &ctx, size: sz)
                            }
                        }
                    }
                default:
                    break
                }
            }
        }
        .frame(width: world.width, height: world.height)
        .allowsHitTesting(false)
    }

    private func revealLabels(_ snap: Snapshot) -> some View {
        let rise = CGFloat(min(1, engine.elapsed / 1.2)) * 60 * scale
        return ZStack {
            ForEach(Array(snap.results.keys.sorted()), id: \.self) { id in
                if let r = snap.results[id], let pose = snap.poses[id], let head = pose.head {
                    VStack(spacing: 2 * scale) {
                        Text(r.total > 0 ? "+\(r.total)" : "\(r.total)")
                            .font(.system(size: 64 * scale, weight: .black, design: .rounded))
                            .foregroundStyle(r.total >= 0 ? Color.green : Color.red)
                        Text(r.note)
                            .font(.system(size: 24 * scale, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .shadow(color: .black, radius: 4)
                    .position(x: head.x * world.width, y: max(60 * scale, head.y * world.height - 90 * scale) - rise)
                }
            }
        }
        .frame(width: world.width, height: world.height)
    }

    // MARK: HUD

    @ViewBuilder private var hud: some View {
        if [Phase.telegraph, .live, .snapshot, .reveal].contains(engine.phase) {
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    Text("\(engine.mode.kind.title) · Round \(engine.round + 1)/\(engine.totalRounds)")
                        .font(.system(size: 22 * scale, weight: .bold, design: .rounded))
                        .padding(.horizontal, 14 * scale).padding(.vertical, 6 * scale)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                    Spacer()
                    HStack(spacing: 10 * scale) {
                        ForEach(engine.players) { p in
                            HStack(spacing: 6 * scale) {
                                AvatarView(player: p, size: 40 * scale)
                                Text("\(p.score)").font(.system(size: 24 * scale, weight: .heavy, design: .rounded))
                            }
                            .opacity(p.isAway ? 0.4 : 1)
                        }
                    }
                    .padding(.horizontal, 10 * scale).padding(.vertical, 5 * scale)
                    .background(Capsule().fill(Color.black.opacity(0.55)))
                }
                .foregroundStyle(.white)
                .padding(16 * scale)

                if !engine.banner.isEmpty {
                    Text(engine.banner)
                        .font(.system(size: (engine.phase == .live ? 72 : 46) * scale, weight: .black, design: .rounded))
                        .foregroundStyle(engine.phase == .live ? Color.yellow : Color.white)
                        .shadow(color: .black.opacity(0.8), radius: 6)
                        .scaleEffect(engine.phase == .live ? 1 + 0.08 * CGFloat(sin(engine.elapsed * 10)) : 1)
                }
                Spacer()
                if engine.phase == .live {
                    let remaining = max(0, Int(ceil(engine.phaseDuration - engine.elapsed)))
                    Text("\(remaining)")
                        .font(.system(size: 96 * scale, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .shadow(color: .black, radius: 6)
                        .padding(.bottom, 20 * scale)
                } else if engine.phase == .telegraph {
                    ProgressView(value: engine.progress)
                        .tint(.yellow)
                        .frame(width: 400 * scale)
                        .scaleEffect(y: 3)
                        .padding(.bottom, 40 * scale)
                }
            }
        }
    }

    // MARK: Phase screens

    @ViewBuilder private var phaseOverlay: some View {
        switch engine.phase {
        case .needsCamera:
            MessageCard(scale: scale, title: "Camera access needed",
                        text: "Jom Snap! needs the camera to see players. Turn it on in Settings > Privacy & Security > Camera > Jom Snap!.")
        case .setup:
            SetupOverlay(engine: engine, scale: scale)
        case .modeIntro:
            VStack(spacing: 18 * scale) {
                Image(systemName: engine.mode.kind.symbol).font(.system(size: 90 * scale))
                Text(engine.mode.kind.title).font(.system(size: 80 * scale, weight: .black, design: .rounded))
                Text(engine.mode.kind.howTo).font(.system(size: 30 * scale, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center).frame(maxWidth: 900 * scale)
                Text("Head −3 · Torso −2 · Arms & legs −1 · Clean round +5")
                    .font(.system(size: 22 * scale, weight: .medium, design: .rounded)).opacity(0.85)
                Text("Hands on head to pause · T-pose to skip")
                    .font(.system(size: 18 * scale, weight: .medium, design: .rounded)).opacity(0.6)
            }
            .foregroundStyle(.white)
        case .scoreboard:
            ScoreboardOverlay(engine: engine, scale: scale, title: "Round \(engine.round + 1) of \(engine.totalRounds)")
        case .results:
            ResultsOverlay(engine: engine, scale: scale)
        default:
            EmptyView()
        }
    }
}

// MARK: - Pieces

struct BoxView: View {
    let solid: Bool
    let alpha: Double
    let durian: Bool
    let scale: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10 * scale)
        if !solid {
            shape.fill(Color.white.opacity(0.12 * alpha))
                .overlay(shape.stroke(Color.white.opacity(alpha), style: StrokeStyle(lineWidth: 4 * scale, dash: [14 * scale, 10 * scale])))
        } else if durian {
            shape.fill(Color(red: 0.47, green: 0.56, blue: 0.13).opacity(0.9))
                .overlay(DurianSpikes().fill(Color(red: 0.3, green: 0.36, blue: 0.05).opacity(0.9)).clipShape(shape))
                .overlay(shape.stroke(Color(red: 0.95, green: 0.85, blue: 0.3), lineWidth: 4 * scale))
        } else {
            shape.fill(LinearGradient(colors: [Color(red: 1, green: 0.3, blue: 0.35).opacity(0.85),
                                              Color(red: 1, green: 0.55, blue: 0.1).opacity(0.8)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(shape.stroke(Color.white, lineWidth: 4 * scale))
                .shadow(color: .black.opacity(0.4), radius: 6 * scale)
        }
    }
}

struct DurianSpikes: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let step: CGFloat = 26
        var y = r.minY + step / 2
        var row = 0
        while y < r.maxY - 6 {
            var x = r.minX + (row % 2 == 0 ? step / 2 : step)
            while x < r.maxX - 6 {
                p.move(to: CGPoint(x: x, y: y - 8))
                p.addLine(to: CGPoint(x: x + 7, y: y + 6))
                p.addLine(to: CGPoint(x: x - 7, y: y + 6))
                p.closeSubpath()
                x += step
            }
            y += step
            row += 1
        }
        return p
    }
}

struct AvatarView: View {
    let player: Player
    let size: CGFloat

    var body: some View {
        ZStack {
            Circle().fill(player.color.opacity(0.35))
            if let a = player.avatar {
                Image(decorative: a, scale: 1).resizable().scaledToFill()
            } else {
                Text(player.name).font(.system(size: size * 0.36, weight: .black, design: .rounded)).foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(player.color, lineWidth: max(2, size * 0.07)))
    }
}

struct MessageCard: View {
    let scale: CGFloat
    let title: String
    let text: String

    var body: some View {
        VStack(spacing: 16 * scale) {
            Text(title).font(.system(size: 44 * scale, weight: .black, design: .rounded))
            Text(text).font(.system(size: 26 * scale, weight: .medium, design: .rounded)).multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .padding(40 * scale)
        .background(RoundedRectangle(cornerRadius: 30 * scale).fill(Color.black.opacity(0.7)))
        .frame(maxWidth: 1000 * scale)
    }
}

struct PausedOverlay: View {
    let scale: CGFloat
    var body: some View {
        ZStack {
            Color.black.opacity(0.6)
            VStack(spacing: 14 * scale) {
                Image(systemName: "pause.circle.fill").font(.system(size: 100 * scale))
                Text("Paused").font(.system(size: 70 * scale, weight: .black, design: .rounded))
                Text("Raise both hands to carry on").font(.system(size: 28 * scale, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(.white)
        }
    }
}

struct SetupOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat

    var body: some View {
        ZStack {
            // Floor guide: where to stand.
            GeometryReader { g in
                Path { p in
                    let w = g.size.width, h = g.size.height
                    p.move(to: CGPoint(x: w * 0.28, y: h * 0.86))
                    p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.86))
                    p.addLine(to: CGPoint(x: w * 0.92, y: h))
                    p.addLine(to: CGPoint(x: w * 0.08, y: h))
                    p.closeSubpath()
                }
                .fill(Color.white.opacity(0.12))
            }
            .allowsHitTesting(false)

            VStack(spacing: 10 * scale) {
                HStack(alignment: .center) {
                    Text("Jom Snap!")
                        .font(.system(size: 54 * scale, weight: .black, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: [.pink, .orange, .yellow], startPoint: .leading, endPoint: .trailing))
                        .shadow(color: .black.opacity(0.6), radius: 4)
                    Spacer()
                    LightMeter(level: engine.lightLevel, scale: scale)
                }
                Text(engine.hint)
                    .font(.system(size: 30 * scale, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 22 * scale).padding(.vertical, 10 * scale)
                    .background(Capsule().fill(Color.black.opacity(0.6)))
                if let d = engine.readyDeadline {
                    Text("Starting in \(max(0, Int(ceil(d - engine.clock))))...")
                        .font(.system(size: 26 * scale, weight: .bold, design: .rounded))
                        .foregroundStyle(.yellow)
                        .shadow(color: .black, radius: 3)
                }
                Spacer()
                HStack(spacing: 22 * scale) {
                    ForEach(engine.players) { p in
                        VStack(spacing: 6 * scale) {
                            AvatarView(player: p, size: 96 * scale)
                            Text(p.isReady ? "\(p.name) ready!" : p.name)
                                .font(.system(size: 22 * scale, weight: .heavy, design: .rounded))
                                .foregroundStyle(p.isReady ? Color.green : Color.white)
                        }
                        .padding(10 * scale)
                        .background(RoundedRectangle(cornerRadius: 18 * scale).fill(Color.black.opacity(0.55)))
                    }
                }
                .padding(.bottom, 14 * scale)
            }
            .padding(20 * scale)
        }
    }
}

struct LightMeter: View {
    let level: Double
    let scale: CGFloat

    var body: some View {
        let ok = level >= 0.14
        HStack(spacing: 8 * scale) {
            Image(systemName: ok ? "sun.max.fill" : "moon.fill")
            ProgressView(value: min(1, level / 0.5)).tint(ok ? .green : .red).frame(width: 110 * scale)
        }
        .font(.system(size: 22 * scale))
        .foregroundStyle(.white)
        .padding(.horizontal, 14 * scale).padding(.vertical, 8 * scale)
        .background(Capsule().fill(Color.black.opacity(0.55)))
    }
}

struct ScoreboardOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat
    let title: String

    var body: some View {
        VStack(spacing: 14 * scale) {
            Text(title).font(.system(size: 40 * scale, weight: .black, design: .rounded))
            ForEach(Array(engine.scoreboardOrder.enumerated()), id: \.element) { rank, id in
                if let p = engine.players.first(where: { $0.id == id }) {
                    HStack(spacing: 18 * scale) {
                        Text("\(rank + 1)").font(.system(size: 34 * scale, weight: .black, design: .rounded)).frame(width: 40 * scale)
                        AvatarView(player: p, size: 70 * scale)
                        Text(p.name).font(.system(size: 32 * scale, weight: .heavy, design: .rounded))
                        if p.doubleBonusNext { Image(systemName: "flame.fill").foregroundStyle(.orange) }
                        Spacer()
                        if p.lastDelta != 0 {
                            Text(p.lastDelta > 0 ? "+\(p.lastDelta)" : "\(p.lastDelta)")
                                .font(.system(size: 26 * scale, weight: .bold, design: .rounded))
                                .foregroundStyle(p.lastDelta > 0 ? Color.green : Color.red)
                        }
                        Text("\(p.score)").font(.system(size: 40 * scale, weight: .black, design: .rounded)).frame(minWidth: 90 * scale, alignment: .trailing)
                    }
                    .padding(.horizontal, 24 * scale).padding(.vertical, 8 * scale)
                    .background(RoundedRectangle(cornerRadius: 18 * scale).fill(p.color.opacity(0.3)))
                    .frame(width: 760 * scale)
                }
            }
        }
        .foregroundStyle(.white)
    }
}

struct ResultsOverlay: View {
    @ObservedObject var engine: GameEngine
    let scale: CGFloat

    var body: some View {
        VStack(spacing: 14 * scale) {
            if let id = engine.scoreboardOrder.first, let w = engine.players.first(where: { $0.id == id }) {
                AvatarView(player: w, size: 150 * scale)
                Text("\(w.name) wins!").font(.system(size: 64 * scale, weight: .black, design: .rounded))
            }
            HStack(spacing: 26 * scale) {
                ForEach(Array(engine.scoreboardOrder.enumerated()), id: \.element) { rank, id in
                    if let p = engine.players.first(where: { $0.id == id }) {
                        VStack(spacing: 4 * scale) {
                            Text("#\(rank + 1)").font(.system(size: 22 * scale, weight: .bold, design: .rounded))
                            AvatarView(player: p, size: 64 * scale)
                            Text("\(p.score)").font(.system(size: 30 * scale, weight: .black, design: .rounded))
                        }
                    }
                }
            }
            if !engine.snapshots.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12 * scale) {
                        ForEach(engine.snapshots.suffix(6)) { s in
                            SnapshotCard(snapshot: s, players: engine.players, settings: engine.settings)
                                .frame(width: 220 * scale, height: 124 * scale)
                                .clipShape(RoundedRectangle(cornerRadius: 10 * scale))
                        }
                    }
                }
                .frame(maxWidth: 1400 * scale, maxHeight: 130 * scale)
            }
            Text("Raise both hands to play again")
                .font(.system(size: 28 * scale, weight: .heavy, design: .rounded))
                .foregroundStyle(.yellow)
        }
        .foregroundStyle(.white)
        .padding(20 * scale)
    }
}

/// A frozen snapshot with its shapes and hit glows, for the gallery and for saving to Photos.
struct SnapshotCard: View {
    let snapshot: Snapshot
    let players: [Player]
    let settings: GameSettings

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .bottomLeading) {
                Image(decorative: snapshot.image, scale: 1).resizable().aspectRatio(contentMode: .fill)
                    .frame(width: g.size.width, height: g.size.height).clipped()
                Canvas { ctx, sz in
                    SceneDrawer.drawItems(snapshot.items, in: &ctx, size: sz, durian: settings.durianSkin)
                    for (id, pose) in snapshot.poses {
                        SceneDrawer.drawSkeleton(pose, color: PlayerPalette.color(id), lineWidth: max(1.5, sz.height / 240), in: &ctx, size: sz)
                        if let r = snapshot.results[id] {
                            SceneDrawer.drawGlows(r.goodPoints, color: .green, radius: sz.height / 80, in: &ctx, size: sz)
                            SceneDrawer.drawGlows(r.hitPoints, color: .red, radius: sz.height / 48, in: &ctx, size: sz)
                        }
                    }
                }
                ForEach(Array(snapshot.results.keys.sorted()), id: \.self) { id in
                    if let r = snapshot.results[id], let head = snapshot.poses[id]?.head {
                        Text(r.total > 0 ? "+\(r.total)" : "\(r.total)")
                            .font(.system(size: g.size.height / 11, weight: .black, design: .rounded))
                            .foregroundStyle(r.total >= 0 ? Color.green : Color.red)
                            .shadow(color: .black, radius: 3)
                            .position(x: head.x * g.size.width, y: max(g.size.height / 12, head.y * g.size.height - g.size.height / 9))
                    }
                }
                Text("Jom Snap! · \(snapshot.title)")
                    .font(.system(size: g.size.height / 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(g.size.height / 60)
                    .background(Color.black.opacity(0.5))
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
    }
}
