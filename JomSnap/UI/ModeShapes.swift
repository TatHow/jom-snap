import SwiftUI

/// Draws the shapes of the v1.7 games. `size` is the camera world on screen; positions in items are
/// normalized to it, and sizes are in camera-height units (multiply by size.height).
struct ModeShape: View {
    let item: DrawItem
    let size: CGSize
    let scale: CGFloat
    let time: Double
    var frozen = false

    private var portrait: Bool { size.height > size.width }
    private func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            content
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    @ViewBuilder private var content: some View {
        switch item {
        case let .wall(holes, approach, solid):
            WallView(holes: holes, approach: approach, solid: solid, time: time)
        case let .laser(seg, solid):
            LaserView(seg: seg, solid: solid, time: frozen ? 0 : time)
        case let .blob(center, radius, team, popped, ghost):
            PaintBlob(team: team, popped: popped, ghost: ghost, time: frozen ? 0 : time)
                .frame(width: radius * size.height * (popped ? 3 : 2), height: radius * size.height * (popped ? 3 : 2))
                .position(pt(center))
        case let .bomb(center, radius, fuse, landed):
            BombView(fuse: fuse, landed: landed, time: frozen ? 0 : time)
                .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                .position(pt(center))
                .animation(frozen ? nil : .spring(response: 0.3, dampingFraction: 0.55), value: center)
        case let .mirrorTarget(points, color, live, label):
            MirrorCard(points: points, color: color, label: label, scale: scale * (live ? 0.85 : 1))
                .position(x: portrait ? size.width / 2 : size.width * 0.84, y: size.height * (portrait ? 0.17 : 0.36))
        case let .shapeTarget(dots, covered, radius, solid, label):
            ShapeTargetView(dots: dots, covered: covered, radius: radius, solid: solid, time: time)
            if !solid {
                PillBanner(text: label, size: 34 * scale, fill: LinearGradient(colors: ModeKind.teamShape.colors, startPoint: .leading, endPoint: .trailing))
                    .position(x: size.width / 2, y: size.height * (portrait ? 0.2 : 0.3))
            }
        case let .slam(rect, warn, alpha, hue):
            SlamView(warn: warn, hue: hue, time: frozen ? 0 : time, scale: scale)
                .opacity(alpha)
                .frame(width: rect.width * size.width, height: rect.height * size.height)
                .position(x: rect.midX * size.width, y: rect.midY * size.height)
        case let .beatMeter(beat, total, combo):
            BeatMeter(beat: beat, total: total, combo: combo, scale: scale)
                .position(x: size.width / 2, y: size.height - 70 * scale)
        case let .boss(center, bossSize, hp, level, hurt):
            BossView(hp: hp, level: level, hurt: hurt, time: frozen ? 0 : time, scale: scale)
                .frame(width: bossSize * size.height, height: bossSize * size.height)
                .position(pt(center))
        case let .weakPoint(center, radius, hit, solid):
            WeakPointView(hit: hit, solid: solid, time: frozen ? 0 : time)
                .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                .position(pt(center))
        case let .band(y, knotX, low, solid):
            BandView(y: y, knotX: knotX, low: low, solid: solid, time: frozen ? 0 : time)
        default:
            EmptyView()
        }
    }
}

// MARK: - Hole in the Wall

struct WallView: View {
    let holes: [[Seg]]
    let approach: Double
    let solid: Bool
    let time: Double

    var body: some View {
        Canvas { ctx, sz in
            func p(_ q: CGPoint) -> CGPoint { CGPoint(x: q.x * sz.width, y: q.y * sz.height) }
            func holePath() -> [(Path, CGFloat)] {
                holes.flatMap { $0 }.map { s in
                    var path = Path()
                    path.move(to: p(s.a))
                    path.addLine(to: p(s.b == s.a ? CGPoint(x: s.a.x + 0.0001, y: s.a.y) : s.b))
                    return (path, s.r * 2 * sz.height)
                }
            }
            // Where to stand: a ghost of each cut-out at its real position.
            ctx.drawLayer { layer in
                layer.opacity = solid ? 0.25 : 0.5
                for (path, w) in holePath() {
                    layer.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
                }
            }
            guard solid else { return }
            // The wall rushes in from far away, growing to full size at the snapshot.
            let s = 0.3 + 0.7 * CGFloat(approach)
            ctx.drawLayer { layer in
                layer.translateBy(x: sz.width / 2, y: sz.height / 2)
                layer.scaleBy(x: s, y: s)
                layer.translateBy(x: -sz.width / 2, y: -sz.height / 2)
                layer.opacity = 0.55 + 0.4 * approach
                let full = CGRect(origin: .zero, size: sz)
                layer.fill(Path(full), with: .linearGradient(Gradient(colors: [Color(red: 0.93, green: 0.45, blue: 0.3), Color(red: 0.7, green: 0.27, blue: 0.2)]),
                                                             startPoint: .zero, endPoint: CGPoint(x: 0, y: sz.height)))
                // Bricks.
                let bh = sz.height / 14, bw = bh * 2.2
                var mortar = Path()
                var row = 0
                var y: CGFloat = 0
                while y < sz.height {
                    mortar.move(to: CGPoint(x: 0, y: y))
                    mortar.addLine(to: CGPoint(x: sz.width, y: y))
                    var x: CGFloat = row % 2 == 0 ? 0 : bw / 2
                    while x < sz.width {
                        mortar.move(to: CGPoint(x: x, y: y))
                        mortar.addLine(to: CGPoint(x: x, y: y + bh))
                        x += bw
                    }
                    y += bh
                    row += 1
                }
                layer.stroke(mortar, with: .color(Color.white.opacity(0.35)), lineWidth: max(1, bh * 0.08))
                // Cut the holes out.
                layer.blendMode = .destinationOut
                for (path, w) in holePath() {
                    layer.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
                }
                layer.blendMode = .normal
                layer.stroke(Path(full), with: .color(.white), lineWidth: 10)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Laser Grid

struct LaserView: View {
    let seg: Seg
    let solid: Bool
    let time: Double

    var body: some View {
        Canvas { ctx, sz in
            var path = Path()
            path.move(to: CGPoint(x: seg.a.x * sz.width, y: seg.a.y * sz.height))
            path.addLine(to: CGPoint(x: seg.b.x * sz.width, y: seg.b.y * sz.height))
            let w = max(2, seg.r * 2 * sz.height)
            let red = Color(red: 1, green: 0.15, blue: 0.35)
            if solid {
                let flicker = 0.85 + 0.15 * sin(time * 40)
                ctx.stroke(path, with: .color(red.opacity(0.35 * flicker)), style: StrokeStyle(lineWidth: w * 4, lineCap: .round))
                ctx.stroke(path, with: .color(red), style: StrokeStyle(lineWidth: w, lineCap: .round))
                ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: w * 0.35, lineCap: .round))
            } else {
                ctx.stroke(path, with: .color(red.opacity(0.8)), style: StrokeStyle(lineWidth: w * 0.6, lineCap: .round, dash: [w * 2, w * 2], dashPhase: CGFloat(time * 60)))
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Paint Splat

struct PaintBlob: View {
    let team: Int
    let popped: Bool
    let ghost: Bool
    let time: Double

    var body: some View {
        let color = PaintSplatMode.teamColors[team % 2]
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                if popped {
                    SplatShape(seed: team)
                        .fill(color.opacity(0.85))
                        .overlay(SplatShape(seed: team).stroke(Color.white, lineWidth: s * 0.03))
                } else {
                    Circle().fill(RadialGradient(colors: [color.opacity(0.7), color], center: .topLeading, startRadius: 0, endRadius: s))
                        .overlay(Circle().stroke(Color.white, style: StrokeStyle(lineWidth: s * 0.06, dash: ghost ? [s * 0.12, s * 0.08] : [])))
                        .overlay(Circle().fill(Color.white.opacity(0.7)).frame(width: s * 0.22, height: s * 0.22).offset(x: -s * 0.18, y: -s * 0.2))
                        .scaleEffect(x: 1 + 0.05 * sin(time * 8), y: 1 - 0.05 * sin(time * 8))
                        .opacity(ghost ? 0.55 : 1)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

/// A paint splat: a lumpy circle.
struct SplatShape: Shape {
    let seed: Int

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY), r = min(rect.width, rect.height) / 2
        let n = 14
        for i in 0...n {
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi
            let k: CGFloat = i % 2 == 0 ? 1.0 : 0.62 + 0.12 * CGFloat((i * 7 + seed * 3) % 4) / 3
            let q = CGPoint(x: c.x + cos(a) * r * k, y: c.y + sin(a) * r * k)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Hot Potato

struct BombView: View {
    let fuse: Double
    let landed: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            let danger = 1 - fuse
            ZStack {
                // Danger zone.
                Circle().fill(Color.red.opacity(landed ? 0.22 + 0.15 * danger : 0.1))
                Circle().stroke(Color.red, style: StrokeStyle(lineWidth: s * 0.03, dash: [s * 0.08, s * 0.05], dashPhase: CGFloat(time * 30)))
                // The potato bomb itself.
                ZStack {
                    Ellipse().fill(LinearGradient(colors: [Color(red: 0.85, green: 0.62, blue: 0.3), Color(red: 0.6, green: 0.38, blue: 0.15)], startPoint: .top, endPoint: .bottom))
                        .frame(width: s * 0.5, height: s * 0.42)
                    HStack(spacing: s * 0.08) {
                        Circle().fill(Color.white).frame(width: s * 0.09).overlay(Circle().fill(Color.black).frame(width: s * 0.045))
                        Circle().fill(Color.white).frame(width: s * 0.09).overlay(Circle().fill(Color.black).frame(width: s * 0.045))
                    }
                    .offset(y: -s * 0.03)
                    Capsule().fill(Color.black.opacity(0.7)).frame(width: s * 0.12, height: s * (0.03 + 0.05 * danger)).offset(y: s * 0.08)
                    // Fuse and spark.
                    Path { p in
                        p.move(to: CGPoint(x: s * 0.5, y: s * 0.3))
                        p.addQuadCurve(to: CGPoint(x: s * 0.62, y: s * (0.3 - 0.14 * fuse)), control: CGPoint(x: s * 0.6, y: s * 0.24))
                    }
                    .stroke(Color(red: 0.3, green: 0.2, blue: 0.1), lineWidth: s * 0.025)
                    .frame(width: s, height: s)
                    Circle().fill(Theme.sun).frame(width: s * 0.08)
                        .shadow(color: .orange, radius: s * 0.05)
                        .scaleEffect(1 + 0.3 * sin(time * 25))
                        .offset(x: s * 0.12, y: -s * (0.2 + 0.14 * fuse))
                }
                .scaleEffect(1 + 0.08 * danger * sin(time * (10 + 20 * danger)))
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

// MARK: - Mirror Me

struct MirrorCard: View {
    let points: [Joint: CGPoint]
    let color: Int
    let label: String
    let scale: CGFloat

    var body: some View {
        let d = 230 * scale
        let tint = color >= 0 ? PlayerPalette.color(color) : Theme.coral
        VStack(spacing: 8 * scale) {
            Canvas { ctx, sz in
                let inset = sz.width * 0.12
                func p(_ q: CGPoint) -> CGPoint { CGPoint(x: inset + q.x * (sz.width - 2 * inset), y: inset + q.y * (sz.height - 2 * inset)) }
                for (a, b) in Joint.bones {
                    guard let pa = points[a], let pb = points[b] else { continue }
                    var path = Path()
                    path.move(to: p(pa))
                    path.addLine(to: p(pb))
                    ctx.stroke(path, with: .color(tint), style: StrokeStyle(lineWidth: sz.width * 0.06, lineCap: .round))
                }
                if let n = points[.nose] {
                    let r = sz.width * 0.08
                    ctx.fill(Path(ellipseIn: CGRect(x: p(n).x - r, y: p(n).y - r, width: 2 * r, height: 2 * r)), with: .color(tint))
                }
            }
            .frame(width: d, height: d)
            .background(RoundedRectangle(cornerRadius: 24 * scale).fill(Color.white))
            .overlay(RoundedRectangle(cornerRadius: 24 * scale).stroke(tint, lineWidth: 6 * scale))
            Text(label)
                .font(Theme.font(24 * scale, .black))
                .foregroundStyle(.white)
                .padding(.horizontal, 16 * scale).padding(.vertical, 6 * scale)
                .background(Capsule().fill(tint))
                .outlined(Theme.navy.opacity(0.4), width: 1.5)
        }
        .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: 6 * scale)
    }
}

// MARK: - Team Shape

struct ShapeTargetView: View {
    let dots: [CGPoint]
    let covered: [Bool]
    let radius: CGFloat
    let solid: Bool
    let time: Double

    var body: some View {
        Canvas { ctx, sz in
            let r = radius * sz.height
            for (i, d) in dots.enumerated() {
                let c = CGPoint(x: d.x * sz.width, y: d.y * sz.height)
                let rect = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
                let on = i < covered.count && covered[i]
                let pulse = 1 + 0.15 * sin(time * 6 + Double(i) * 0.5)
                if on {
                    ctx.fill(Path(ellipseIn: rect.insetBy(dx: -r * 0.4, dy: -r * 0.4)), with: .color(Theme.mint.opacity(0.5)))
                    ctx.fill(Path(ellipseIn: rect), with: .color(Theme.mint))
                } else if solid {
                    ctx.fill(Path(ellipseIn: rect.insetBy(dx: r * (1 - pulse), dy: r * (1 - pulse))), with: .color(Theme.sun.opacity(0.9)))
                    ctx.stroke(Path(ellipseIn: rect), with: .color(.white), lineWidth: max(2, r * 0.25))
                } else {
                    ctx.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: max(2, r * 0.25), dash: [r * 0.5, r * 0.35]))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Rhythm Dodge and Boss Battle slams

struct SlamView: View {
    let warn: Bool
    let hue: Int
    let time: Double
    let scale: CGFloat

    private var color: Color {
        [Color(red: 1, green: 0.3, blue: 0.45), Color(red: 0.7, green: 0.35, blue: 1), Color(red: 1, green: 0.62, blue: 0.15)][hue % 3]
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26 * scale)
        ZStack {
            if warn {
                shape.fill(color.opacity(0.22))
                shape.stroke(color, style: StrokeStyle(lineWidth: 6 * scale, dash: [18 * scale, 12 * scale], dashPhase: CGFloat(time * 80)))
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 54 * scale, weight: .black))
                    .foregroundStyle(.white, color)
                    .opacity(0.6 + 0.4 * sin(time * 12))
            } else {
                shape.fill(LinearGradient(colors: [color, color.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                shape.stroke(Color.white, lineWidth: 8 * scale)
                // Angry block face.
                VStack(spacing: 10 * scale) {
                    HStack(spacing: 26 * scale) {
                        Capsule().fill(Theme.navy).frame(width: 30 * scale, height: 12 * scale).rotationEffect(.degrees(20))
                        Capsule().fill(Theme.navy).frame(width: 30 * scale, height: 12 * scale).rotationEffect(.degrees(-20))
                    }
                    Capsule().fill(Theme.navy).frame(width: 46 * scale, height: 10 * scale)
                }
            }
        }
    }
}

struct BeatMeter: View {
    let beat: Int
    let total: Int
    let combo: Int
    let scale: CGFloat

    var body: some View {
        HStack(spacing: 10 * scale) {
            ForEach(0..<total, id: \.self) { i in
                Circle()
                    .fill(i < beat ? Theme.sun : Color.white.opacity(0.35))
                    .frame(width: 22 * scale, height: 22 * scale)
                    .overlay(Circle().stroke(Color.white, lineWidth: 3 * scale))
                    .scaleEffect(i == beat - 1 ? 1.35 : 1)
            }
            if combo >= 2 {
                Text("Combo x\(combo)")
                    .font(Theme.font(24 * scale, .black))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14 * scale).padding(.vertical, 4 * scale)
                    .background(Capsule().fill(Theme.party))
            }
        }
        .padding(.horizontal, 18 * scale).padding(.vertical, 10 * scale)
        .background(Capsule().fill(Theme.navy.opacity(0.7)))
    }
}

// MARK: - Boss Battle

struct BossView: View {
    let hp: Double
    let level: Int
    let hurt: Bool
    let time: Double
    let scale: CGFloat

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            VStack(spacing: s * 0.05) {
                // Health bar.
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.navy.opacity(0.8))
                    Capsule().fill(LinearGradient(colors: [Theme.coral, Theme.sun], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, s * 1.4 * hp))
                    Text("BOSS \(level + 1)")
                        .font(Theme.font(max(10, s * 0.09), .black)).foregroundStyle(.white)
                        .padding(.leading, s * 0.05)
                }
                .frame(width: s * 1.4, height: s * 0.14)
                .overlay(Capsule().stroke(Color.white, lineWidth: max(2, s * 0.02)))
                BoxCharacter(look: BoxLook(theme: .monster, variant: level), solid: true, time: time)
                    .frame(width: s * 0.9, height: s * 0.8)
                    .colorMultiply(hurt ? Color(red: 1, green: 0.5, blue: 0.5) : .white)
                    .rotationEffect(.degrees(hurt ? 8 * sin(time * 50) : 2 * sin(time * 2)))
                    .offset(y: CGFloat(sin(time * 2.5)) * s * 0.03)
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

struct WeakPointView: View {
    let hit: Bool
    let solid: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                if hit {
                    StarShape().fill(Theme.sun).frame(width: s * 1.6, height: s * 1.6)
                    Text("POW!").font(Theme.font(s * 0.4, .black)).foregroundStyle(Theme.navy)
                } else {
                    Circle().fill(Color(red: 0.4, green: 1, blue: 0.9).opacity(solid ? 0.35 : 0.15)).scaleEffect(1.5 + 0.2 * sin(time * 6))
                    Circle().fill(RadialGradient(colors: [.white, Color(red: 0.3, green: 0.95, blue: 0.85)], center: .center, startRadius: 0, endRadius: s / 2))
                        .overlay(Circle().stroke(Color.white, style: StrokeStyle(lineWidth: s * 0.08, dash: solid ? [] : [s * 0.15, s * 0.1])))
                        .opacity(solid ? 1 : 0.5)
                    Image(systemName: "hand.raised.fill").font(.system(size: s * 0.4, weight: .black)).foregroundStyle(Theme.navy.opacity(0.7))
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

// MARK: - Rubber Band Jump

struct BandView: View {
    let y: CGFloat
    let knotX: CGFloat
    let low: Bool
    let solid: Bool
    let time: Double

    var body: some View {
        Canvas { ctx, sz in
            let yy = y * sz.height
            let kx = knotX * sz.width
            // The band dips a little where the knot is, like a stretched rubber band.
            var path = Path()
            path.move(to: CGPoint(x: 0, y: yy))
            path.addQuadCurve(to: CGPoint(x: sz.width, y: yy), control: CGPoint(x: kx, y: yy + (solid ? 18 : 6)))
            let colors: [Color] = [Theme.coral, Theme.sun, Theme.mint, Color(red: 0.35, green: 0.6, blue: 1)]
            let w = sz.height * 0.018
            ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: w * 1.8, lineCap: .round))
            ctx.stroke(path, with: .linearGradient(Gradient(colors: colors + colors), startPoint: .zero, endPoint: CGPoint(x: sz.width, y: 0)),
                       style: StrokeStyle(lineWidth: w, lineCap: .round, dash: solid ? [] : [w * 2, w * 1.5]))
            // Knot and arrow saying what to do.
            if solid {
                let r = w * 2.2
                ctx.fill(Path(ellipseIn: CGRect(x: kx - r, y: yy + 6 - r, width: 2 * r, height: 2 * r)), with: .color(Theme.coral))
                ctx.stroke(Path(ellipseIn: CGRect(x: kx - r, y: yy + 6 - r, width: 2 * r, height: 2 * r)), with: .color(.white), lineWidth: w * 0.4)
            }
            let label = ctx.resolve(Text(low ? "▲ JUMP ▲" : "▼ DUCK ▼").font(.system(size: sz.height * 0.04, weight: .black, design: .rounded)).foregroundColor(.white))
            ctx.draw(label, at: CGPoint(x: sz.width * 0.12, y: low ? yy - sz.height * 0.05 : yy + sz.height * 0.05))
        }
        .allowsHitTesting(false)
    }
}
