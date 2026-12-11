import SwiftUI

/// Draws every on-screen shape for the camera world. Used live and in snapshots. Characters and props are
/// Kenney models (CC0) rendered to PNG (see tools/art/README.md), not shapes drawn in code (Kelvin, 2026-12-11).
struct ShapesLayer: View {
    let items: [DrawItem]
    let size: CGSize
    let scale: CGFloat
    let time: Double
    var frozen = false

    private var portrait: Bool { size.height > size.width }
    private func pt(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                switch item {
                case let .box(r, solid, alpha, look):
                    BuddySprite(look: look, solid: solid, time: frozen ? 0 : time)
                        .opacity(alpha)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                case let .goodie(center, radius, solid, collected):
                    StarGoodie(solid: solid, collected: collected, time: frozen ? 0 : time)
                        .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                        .position(pt(center))
                case let .watcher(look, facing, card, label):
                    WatcherView(look: look, facing: facing, card: card, label: label, scale: scale, time: frozen ? 0 : time)
                        .frame(width: size.width, height: size.height)
                case let .facePrompt(raw, live):
                    FacePromptCard(goal: FaceGoal(rawValue: raw) ?? .bigO, scale: scale * (live ? 0.7 : 1.15), time: time)
                        .position(x: live ? (portrait ? size.width / 2 : size.width * 0.86) : size.width / 2,
                                  y: live ? size.height * (portrait ? 0.2 : 0.3) : size.height * 0.45)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: live)
                case let .sprite(name, center, side, alpha, angle):
                    Image(name)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: side * size.height, height: side * size.height)
                        .rotationEffect(.degrees(angle))
                        .opacity(alpha)
                        .position(pt(center))
                case let .popText(center, text, good, h):
                    Text(text)
                        .font(Theme.font(max(14, h * size.height * 0.5), .black))
                        .foregroundStyle(good ? Theme.mint : Theme.coral)
                        .outlined(.white, width: 2.5 * scale)
                        .fixedSize()
                        .position(pt(center))
                default:
                    ModeShape(item: item, size: size, scale: scale, time: time, frozen: frozen)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

/// A box buddy (Dodge & Grab): a rendered Kenney character filling its box, bobbing a little. While it's a
/// warning it's see-through, with a dashed outline showing where it will be.
struct BuddySprite: View {
    let look: BoxLook
    let solid: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, m = min(w, h)
            ZStack {
                if !solid {
                    RoundedRectangle(cornerRadius: m * 0.22)
                        .fill(Color.white.opacity(0.16))
                        .overlay(RoundedRectangle(cornerRadius: m * 0.22)
                            .stroke(Color.white, style: StrokeStyle(lineWidth: max(2, m * 0.04), dash: [m * 0.12, m * 0.09])))
                }
                Image(look.sprite)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: w * 0.96, height: h * 0.96)
                    .opacity(solid ? 1 : 0.55)
                    .shadow(color: Theme.navy.opacity(solid ? 0.35 : 0), radius: 0, x: 0, y: m * 0.04)
                    .rotationEffect(.degrees(solid ? 4 * sin(time * 3 + Double(look.variant)) : 0))
                    .offset(y: solid ? CGFloat(sin(time * 5 + Double(look.variant) * 1.3)) * m * 0.03 : 0)
            }
            .frame(width: w, height: h)
        }
    }
}

/// A golden star to grab (a Kenney Platformer star). See-through while it's a warning; shows its points when grabbed.
struct StarGoodie: View {
    let solid: Bool
    let collected: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle().fill(Color(red: 1, green: 0.9, blue: 0.35).opacity(solid ? (collected ? 0.7 : 0.35) : 0.15))
                    .scaleEffect(collected ? 1.9 : 1.35)
                Image("ItemStar")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: s * 1.1, height: s * 1.1)
                    .rotationEffect(.degrees(sin(time * 3) * 10))
                    .opacity(solid ? 1 : 0.5)
                if collected {
                    Text("+2").font(Theme.font(s * 0.5, .black)).foregroundStyle(Theme.mint)
                        .outlined(.white, width: 2).offset(y: -s * 0.95)
                        .fixedSize()
                }
            }
            .frame(width: s, height: s)
            .scaleEffect(solid && !collected ? 1 + 0.06 * CGFloat(sin(time * 6)) : 1)
        }
    }
}

/// Statue Tag's watcher, at the top of the screen: its back while players dance, its face when it turns to
/// catch them. A Kenney model rendered from the back and the front (two pictures), flipped like a card as it
/// turns. From stage 7 it holds up the pose to freeze in.
struct WatcherView: View {
    let look: Int
    let facing: Double
    let card: [Joint: CGPoint]
    let label: String
    let scale: CGFloat
    let time: Double

    private var watcher: StatueWatcher { StatueWatcher(rawValue: look) ?? .kid }

    var body: some View {
        GeometryReader { g in
            let side = min(g.size.height * 0.3, g.size.width * 0.3)
            let front = facing >= 0.5
            let looking = facing >= 0.99
            VStack(spacing: 6 * scale) {
                ZStack {
                    Circle().fill((looking ? Theme.coral : Theme.mint).opacity(0.35))
                        .overlay(Circle().stroke(Color.white, lineWidth: 5 * scale))
                    Image(front ? watcher.front : watcher.back)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .padding(side * 0.06)
                        // Turning round: squeezed flat halfway, like a card flipping over.
                        .scaleEffect(x: max(0.08, CGFloat(abs(cos(facing * .pi)))), y: 1)
                        .rotationEffect(.degrees(looking ? 0 : 3 * sin(time * 6)))
                }
                .frame(width: side, height: side)
                .shadow(color: Theme.navy.opacity(0.4), radius: 0, x: 0, y: 6 * scale)
                Text(looking ? "FREEZE!" : "Dance!")
                    .font(Theme.font(30 * scale, .black))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18 * scale).padding(.vertical, 4 * scale)
                    .background(Capsule().fill(looking ? Theme.coral : Theme.mint))
                    .overlay(Capsule().stroke(Color.white, lineWidth: 3 * scale))
            }
            .position(x: g.size.width / 2, y: side / 2 + g.size.height * 0.06)
            if !card.isEmpty {
                MirrorCard(points: card, color: -1, label: label, scale: scale * 0.75)
                    .position(x: g.size.width * (g.size.width > g.size.height ? 0.85 : 0.5),
                              y: g.size.height * (g.size.width > g.size.height ? 0.36 : 0.5))
            }
        }
    }
}

/// A cartoon face showing the expression to copy, with its name underneath.
struct FacePromptCard: View {
    let goal: FaceGoal
    let scale: CGFloat
    let time: Double

    var body: some View {
        let d = 220 * scale
        VStack(spacing: 12 * scale) {
            PromptFace(goal: goal, time: time)
                .frame(width: d, height: d)
            Text(goal.title)
                .font(Theme.font(34 * scale, .black))
                .foregroundStyle(.white)
                .outlined(Theme.navy.opacity(0.5), width: 2 * scale)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(22 * scale)
        .background(RoundedRectangle(cornerRadius: 40 * scale)
            .fill(LinearGradient(colors: ModeKind.funnyFaces.colors, startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 40 * scale).stroke(Color.white, lineWidth: 7 * scale))
        .shadow(color: Theme.navy.opacity(0.45), radius: 0, x: 0, y: 8 * scale)
        .rotationEffect(.degrees(sin(time * 3) * 2))
    }
}

/// The face to copy, built from the goal's parts, so double faces (wink + big O, tilt + sleepy...) show both.
struct PromptFace: View {
    let goal: FaceGoal
    let time: Double

    var body: some View {
        GeometryReader { g in
            let m = min(g.size.width, g.size.height)
            let ink = Theme.navy
            let closed = goal.sleeps
            let look: CGFloat = goal.peeks ? CGFloat(sin(time * 2.5) >= 0 ? 1 : -1) * m * 0.05 : 0
            ZStack {
                Circle().fill(Color(red: 1.0, green: 0.84, blue: 0.25))
                Circle().stroke(ink, lineWidth: m * 0.035)
                // Cheeks
                HStack(spacing: m * 0.42) {
                    Ellipse().fill(Color.pink.opacity(0.45)).frame(width: m * 0.14, height: m * 0.1)
                    Ellipse().fill(Color.pink.opacity(0.45)).frame(width: m * 0.14, height: m * 0.1)
                }
                .offset(y: m * 0.1)
                // Eyes
                HStack(spacing: m * 0.2) {
                    eye(m: m, closed: closed || goal.winks, look: look, ink: ink)
                    eye(m: m, closed: closed, look: look, ink: ink)
                }
                .offset(y: -m * 0.1)
                mouth(m: m, ink: ink)
                    .offset(y: m * 0.22)
                if closed {
                    Text("z z")
                        .font(.system(size: m * 0.16, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .outlined(ink, width: 2)
                        .offset(x: m * 0.42, y: -m * 0.42 - CGFloat(sin(time * 2)) * m * 0.03)
                }
                if goal.peeks {
                    Image(systemName: "arrow.left.and.right")
                        .font(.system(size: m * 0.16, weight: .black))
                        .foregroundStyle(.white)
                        .offset(y: -m * 0.56)
                }
            }
            .frame(width: m, height: m)
            .rotationEffect(.degrees(goal.tilts ? 22 * sin(time * 2.2).polarity : 0))
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: goal.tilts ? sin(time * 2.2).polarity : 0)
        }
    }

    @ViewBuilder
    private func eye(m: CGFloat, closed: Bool, look: CGFloat, ink: Color) -> some View {
        if closed {
            ClosedEye()
                .stroke(ink, style: StrokeStyle(lineWidth: m * 0.04, lineCap: .round))
                .frame(width: m * 0.16, height: m * 0.07)
        } else {
            ZStack {
                Ellipse().fill(Color.white).frame(width: m * 0.17, height: m * 0.21)
                Ellipse().stroke(ink, lineWidth: m * 0.025).frame(width: m * 0.17, height: m * 0.21)
                Circle().fill(ink).frame(width: m * 0.09, height: m * 0.09).offset(x: look)
            }
        }
    }

    @ViewBuilder
    private func mouth(m: CGFloat, ink: Color) -> some View {
        if goal.oMouth {
            Ellipse().fill(Color(red: 0.55, green: 0.1, blue: 0.2))
                .overlay(Ellipse().stroke(ink, lineWidth: m * 0.03))
                .frame(width: m * 0.2, height: m * 0.26)
        } else if goal.sleeps {
            Capsule().fill(ink).frame(width: m * 0.12, height: m * 0.03)
        } else {
            Smile()
                .stroke(ink, style: StrokeStyle(lineWidth: m * 0.04, lineCap: .round))
                .frame(width: m * 0.32, height: m * 0.12)
        }
    }
}

private extension Double {
    var polarity: Double { self >= 0 ? 1 : -1 }
}

struct Smile: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 1.6))
        return p
    }
}

/// A downward arc for a shut eye.
struct ClosedEye: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 2))
        return p
    }
}

/// A five-pointed star, for the "POW!" burst.
struct StarShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), outer = min(r.width, r.height) / 2, inner = outer * 0.45
        for i in 0..<10 {
            let a = CGFloat(i) * .pi / 5 - .pi / 2
            let rad = i % 2 == 0 ? outer : inner
            let q = CGPoint(x: c.x + cos(a) * rad, y: c.y + sin(a) * rad)
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}
