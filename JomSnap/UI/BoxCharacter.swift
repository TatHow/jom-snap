import SwiftUI

/// Draws every on-screen shape (box characters, bubbles) for the camera world. Used live and in snapshots.
struct ShapesLayer: View {
    let items: [DrawItem]
    let size: CGSize
    let scale: CGFloat
    let time: Double
    var frozen = false

    private var portrait: Bool { size.height > size.width }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                switch item {
                case let .box(r, solid, alpha, look):
                    BoxCharacter(look: look, solid: solid, time: time, frozen: frozen)
                        .opacity(alpha)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                case let .goodie(center, radius, solid, collected):
                    StarGoodie(solid: solid, collected: collected, time: time)
                        .frame(width: radius * size.height * 2, height: radius * size.height * 2)
                        .position(x: center.x * size.width, y: center.y * size.height)
                case let .light(green):
                    TrafficLight(green: green, scale: scale, time: time)
                        .position(x: size.width / 2, y: size.height * 0.32)
                case let .facePrompt(raw, live):
                    FacePromptCard(goal: FaceGoal(rawValue: raw) ?? .bigO, scale: scale * (live ? 0.7 : 1.15), time: time)
                        .position(x: live ? (portrait ? size.width / 2 : size.width * 0.86) : size.width / 2,
                                  y: live ? size.height * (portrait ? 0.2 : 0.3) : size.height * 0.45)
                        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: live)
                default:
                    ModeShape(item: item, size: size, scale: scale, time: time, frozen: frozen)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

/// A box with a personality: wobbly jellies, fruit, presents and robots, each with a face.
struct BoxCharacter: View {
    let look: BoxLook
    let solid: Bool
    let time: Double
    var frozen = false

    private var v: Int { look.variant }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, m = min(w, h)
            ZStack {
                if solid {
                    bodyShape(w: w, h: h, m: m)
                    face(m: m)
                        .offset(y: faceOffset(h: h))
                } else {
                    // Warning ghost: a dashed outline with a peeking face.
                    RoundedRectangle(cornerRadius: m * 0.25)
                        .fill(Color.white.opacity(0.18))
                        .overlay(RoundedRectangle(cornerRadius: m * 0.25)
                            .stroke(Color.white, style: StrokeStyle(lineWidth: max(2, m * 0.05), dash: [m * 0.14, m * 0.1])))
                    face(m: m).opacity(0.8)
                }
            }
            .frame(width: w, height: h)
            .scaleEffect(x: squash, y: 2 - squash)
        }
    }

    private var squash: CGFloat {
        guard solid, !frozen, look.theme == .jelly else { return 1 }
        return 1 + 0.06 * CGFloat(sin(time * 7 + Double(v)))
    }

    private func faceOffset(h: CGFloat) -> CGFloat {
        switch look.theme {
        case .gift: return h * 0.12
        case .robot: return -h * 0.02
        default: return 0
        }
    }

    // MARK: Bodies

    @ViewBuilder private func bodyShape(w: CGFloat, h: CGFloat, m: CGFloat) -> some View {
        switch look.theme {
        case .jelly:
            let palette: [Color] = [Color(red: 1, green: 0.45, blue: 0.7), Color(red: 0.35, green: 0.85, blue: 0.6),
                                    Color(red: 1, green: 0.8, blue: 0.2), Color(red: 0.45, green: 0.6, blue: 1)]
            let c = palette[v % palette.count]
            RoundedRectangle(cornerRadius: m * 0.32)
                .fill(LinearGradient(colors: [c.opacity(0.75), c], startPoint: .top, endPoint: .bottom))
                .overlay(
                    Ellipse().fill(Color.white.opacity(0.55))
                        .frame(width: w * 0.35, height: h * 0.16)
                        .offset(x: -w * 0.18, y: -h * 0.3)
                )
                .overlay(RoundedRectangle(cornerRadius: m * 0.32).stroke(Color.white, lineWidth: m * 0.05))
                .shadow(color: c.opacity(0.7), radius: m * 0.1)

        case .fruit:
            fruitBody(w: w, h: h, m: m)

        case .gift:
            let palette: [Color] = [Color(red: 1, green: 0.3, blue: 0.35), Color(red: 0.3, green: 0.55, blue: 1),
                                    Color(red: 0.65, green: 0.35, blue: 0.95), Color(red: 0.2, green: 0.75, blue: 0.45)]
            let c = palette[v % palette.count]
            ZStack {
                RoundedRectangle(cornerRadius: m * 0.12).fill(c)
                Rectangle().fill(Theme.sun).frame(width: w * 0.18)
                Rectangle().fill(Theme.sun).frame(height: h * 0.14).offset(y: -h * 0.18)
                // Bow
                HStack(spacing: 0) {
                    Ellipse().fill(Theme.sun).frame(width: w * 0.32, height: h * 0.22).rotationEffect(.degrees(-20))
                    Ellipse().fill(Theme.sun).frame(width: w * 0.32, height: h * 0.22).rotationEffect(.degrees(20))
                }
                .offset(y: -h * 0.52)
                RoundedRectangle(cornerRadius: m * 0.12).stroke(Color.white, lineWidth: m * 0.05)
            }
            .shadow(color: Theme.navy.opacity(0.35), radius: 0, x: 0, y: m * 0.06)

        case .robot:
            let blink = Int(time * 3 + Double(v)) % 2 == 0
            ZStack {
                RoundedRectangle(cornerRadius: m * 0.16)
                    .fill(LinearGradient(colors: [Color(red: 0.78, green: 0.85, blue: 0.95), Color(red: 0.45, green: 0.55, blue: 0.72)],
                                         startPoint: .top, endPoint: .bottom))
                // Antenna
                VStack(spacing: 0) {
                    Circle().fill(blink ? Color.red : Theme.sun).frame(width: m * 0.16, height: m * 0.16)
                    Rectangle().fill(Color.gray).frame(width: m * 0.04, height: h * 0.14)
                }
                .offset(y: -h * 0.58)
                // Bolts
                ForEach(0..<4, id: \.self) { i in
                    Circle().fill(Color.gray.opacity(0.8)).frame(width: m * 0.07, height: m * 0.07)
                        .offset(x: (i % 2 == 0 ? -1 : 1) * w * 0.36, y: (i < 2 ? -1 : 1) * h * 0.38)
                }
                RoundedRectangle(cornerRadius: m * 0.16).stroke(Color.white, lineWidth: m * 0.05)
            }
            .shadow(color: Color.cyan.opacity(0.6), radius: m * 0.1)

        case .monster:
            let palette: [Color] = [Color(red: 0.61, green: 0.35, blue: 1), Color(red: 0.24, green: 0.84, blue: 0.55),
                                    Color(red: 1, green: 0.45, blue: 0.3), Color(red: 0.3, green: 0.6, blue: 1)]
            let c = palette[v % palette.count]
            ZStack {
                // Horns
                HStack(spacing: w * 0.36) {
                    Horn().fill(Color(red: 1, green: 0.92, blue: 0.66)).frame(width: w * 0.2, height: h * 0.26)
                    Horn().fill(Color(red: 1, green: 0.92, blue: 0.66)).frame(width: w * 0.2, height: h * 0.26).scaleEffect(x: -1)
                }
                .offset(y: -h * 0.56)
                RoundedRectangle(cornerRadius: m * 0.28).fill(c)
                // Fangs
                HStack(spacing: w * 0.08) {
                    Triangle().fill(Color.white).frame(width: w * 0.1, height: h * 0.1).rotationEffect(.degrees(180))
                    Triangle().fill(Color.white).frame(width: w * 0.1, height: h * 0.1).rotationEffect(.degrees(180))
                }
                .offset(y: h * 0.3)
                RoundedRectangle(cornerRadius: m * 0.28).stroke(Color.white, lineWidth: m * 0.05)
            }
            .shadow(color: c.opacity(0.7), radius: m * 0.1)
        }
    }

    @ViewBuilder private func fruitBody(w: CGFloat, h: CGFloat, m: CGFloat) -> some View {
        switch v % 3 {
        case 0: // Durian
            ZStack {
                RoundedRectangle(cornerRadius: m * 0.3).fill(Color(red: 0.55, green: 0.65, blue: 0.15))
                DurianSpikes().fill(Color(red: 0.35, green: 0.42, blue: 0.08)).clipShape(RoundedRectangle(cornerRadius: m * 0.3))
                Capsule().fill(Color(red: 0.45, green: 0.3, blue: 0.1)).frame(width: m * 0.08, height: h * 0.2).offset(y: -h * 0.55)
                RoundedRectangle(cornerRadius: m * 0.3).stroke(Color(red: 0.95, green: 0.85, blue: 0.3), lineWidth: m * 0.05)
            }
        case 1: // Watermelon
            ZStack {
                RoundedRectangle(cornerRadius: m * 0.35).fill(Color(red: 0.2, green: 0.65, blue: 0.25))
                HStack(spacing: w * 0.12) {
                    ForEach(0..<3, id: \.self) { _ in
                        Capsule().fill(Color(red: 0.08, green: 0.4, blue: 0.12)).frame(width: w * 0.08)
                    }
                }
                .padding(.vertical, h * 0.06)
                RoundedRectangle(cornerRadius: m * 0.35).stroke(Color.white, lineWidth: m * 0.05)
            }
        default: // Pineapple
            ZStack {
                RoundedRectangle(cornerRadius: m * 0.3).fill(Color(red: 1, green: 0.72, blue: 0.15))
                PineapplePattern().stroke(Color(red: 0.8, green: 0.45, blue: 0.05), lineWidth: m * 0.025)
                    .clipShape(RoundedRectangle(cornerRadius: m * 0.3))
                HStack(spacing: -m * 0.05) {
                    ForEach(0..<3, id: \.self) { i in
                        Leaf().fill(Color(red: 0.2, green: 0.7, blue: 0.3))
                            .frame(width: w * 0.2, height: h * (i == 1 ? 0.36 : 0.26))
                    }
                }
                .offset(y: -h * 0.6)
                RoundedRectangle(cornerRadius: m * 0.3).stroke(Color.white, lineWidth: m * 0.05)
            }
        }
    }

    // MARK: Face

    private func face(m: CGFloat) -> some View {
        let blinking = !frozen && (time + Double(v) * 0.7).truncatingRemainder(dividingBy: 3.2) < 0.15
        let look = frozen ? 0 : CGFloat(sin(time * 1.5 + Double(v))) * m * 0.035
        let eye = m * 0.22
        return VStack(spacing: m * 0.06) {
            HStack(spacing: m * 0.12) {
                ForEach(0..<2, id: \.self) { _ in
                    ZStack {
                        Circle().fill(Color.white)
                        Circle().fill(Theme.navy).frame(width: eye * 0.5, height: eye * 0.5).offset(x: look)
                    }
                    .frame(width: eye, height: eye)
                    .scaleEffect(y: blinking ? 0.1 : 1)
                }
            }
            if frozen {
                // Surprised "O" mouth at the snapshot.
                Ellipse().fill(Theme.navy).frame(width: m * 0.16, height: m * 0.2)
            } else {
                Smile().stroke(Theme.navy, style: StrokeStyle(lineWidth: m * 0.05, lineCap: .round))
                    .frame(width: m * 0.3, height: m * 0.12)
            }
        }
    }
}

struct Smile: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 1.6))
        return p
    }
}

struct Leaf: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.maxX, y: r.midY))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.minY), control: CGPoint(x: r.minX, y: r.midY))
        return p
    }
}

struct PineapplePattern: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let step = max(8, r.width / 4)
        var x = r.minX - r.height
        while x < r.maxX + r.height {
            p.move(to: CGPoint(x: x, y: r.minY)); p.addLine(to: CGPoint(x: x + r.height, y: r.maxY))
            p.move(to: CGPoint(x: x + r.height, y: r.minY)); p.addLine(to: CGPoint(x: x, y: r.maxY))
            x += step
        }
        return p
    }
}

struct DurianSpikes: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let step = max(10, min(r.width, r.height) / 4)
        var y = r.minY + step / 2
        var row = 0
        while y < r.maxY {
            var x = r.minX + (row % 2 == 0 ? step / 2 : step)
            while x < r.maxX {
                p.move(to: CGPoint(x: x, y: y - step * 0.3))
                p.addLine(to: CGPoint(x: x + step * 0.25, y: y + step * 0.22))
                p.addLine(to: CGPoint(x: x - step * 0.25, y: y + step * 0.22))
                p.closeSubpath()
                x += step
            }
            y += step
            row += 1
        }
        return p
    }
}

struct Horn: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.2, y: r.minY), control: CGPoint(x: r.minX - r.width * 0.2, y: r.midY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.midY))
        p.closeSubpath()
        return p
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct StarShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), R = min(r.width, r.height) / 2
        for i in 0..<10 {
            let a = -Double.pi / 2 + Double(i) * Double.pi / 5
            let rr = i % 2 == 0 ? R : R * 0.46
            let pt = CGPoint(x: c.x + rr * CGFloat(cos(a)), y: c.y + rr * CGFloat(sin(a)))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// A golden star to grab. Dashed while it's a warning; bursts when collected.
struct StarGoodie: View {
    let solid: Bool
    let collected: Bool
    let time: Double

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                if solid {
                    Circle().fill(Color(red: 1, green: 0.9, blue: 0.35).opacity(collected ? 0.7 : 0.35))
                        .scaleEffect(collected ? 1.9 : 1.35)
                    StarShape()
                        .fill(LinearGradient(colors: [Color(red: 1, green: 0.94, blue: 0.48), Color(red: 1, green: 0.7, blue: 0)],
                                             startPoint: .top, endPoint: .bottom))
                        .overlay(StarShape().stroke(Color.white, style: StrokeStyle(lineWidth: s * 0.07, lineJoin: .round)))
                        .rotationEffect(.degrees(sin(time * 3) * 8))
                    Image(systemName: "sparkle")
                        .font(.system(size: s * 0.35, weight: .black))
                        .foregroundStyle(.white)
                        .offset(x: s * 0.45, y: -s * 0.5)
                        .opacity(0.6 + 0.4 * sin(time * 5))
                    if collected {
                        Text("+3").font(Theme.font(s * 0.45, .black)).foregroundStyle(Theme.mint)
                            .outlined(.white, width: 2).offset(y: -s * 0.9)
                    }
                } else {
                    StarShape().fill(Color.white.opacity(0.2))
                        .overlay(StarShape().stroke(Color.white, style: StrokeStyle(lineWidth: s * 0.06, lineJoin: .round, dash: [s * 0.12, s * 0.09])))
                }
            }
            .frame(width: s, height: s)
            .scaleEffect(solid && !collected ? 1 + 0.06 * CGFloat(sin(time * 6)) : 1)
        }
    }
}

/// Statue Tag's traffic light, with a face.
struct TrafficLight: View {
    let green: Bool
    let scale: CGFloat
    let time: Double

    var body: some View {
        let lamp = 100 * scale
        VStack(spacing: 22 * scale) {
            bulb(on: !green, color: Color(red: 1, green: 0.23, blue: 0.3), size: lamp)
            bulb(on: green, color: Color(red: 0.2, green: 0.9, blue: 0.45), size: lamp)
        }
        .padding(.vertical, 22 * scale).padding(.horizontal, 22 * scale)
        .background(RoundedRectangle(cornerRadius: 50 * scale).fill(Color(red: 0.17, green: 0.18, blue: 0.36)))
        .overlay(RoundedRectangle(cornerRadius: 50 * scale).stroke(Color.white, lineWidth: 8 * scale))
        .shadow(color: Theme.navy.opacity(0.45), radius: 0, x: 0, y: 8 * scale)
        .rotationEffect(.degrees(green ? sin(time * 8) * 6 : 0))
    }

    @ViewBuilder private func bulb(on: Bool, color: Color, size: CGFloat) -> some View {
        ZStack {
            Circle().fill(on ? color : color.opacity(0.22))
            if on {
                HStack(spacing: size * 0.2) {
                    Capsule().fill(Color.white).frame(width: size * 0.16, height: size * 0.22)
                    Capsule().fill(Color.white).frame(width: size * 0.16, height: size * 0.22)
                }
                .offset(y: -size * 0.08)
                if green {
                    Smile().stroke(Theme.navy, style: StrokeStyle(lineWidth: size * 0.06, lineCap: .round))
                        .frame(width: size * 0.36, height: size * 0.12).offset(y: size * 0.2)
                } else {
                    Capsule().fill(Theme.navy).frame(width: size * 0.3, height: size * 0.07).offset(y: size * 0.22)
                }
            }
        }
        .frame(width: size, height: size)
        .shadow(color: on ? color : .clear, radius: on ? size * 0.4 : 0)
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

struct PromptFace: View {
    let goal: FaceGoal
    let time: Double

    var body: some View {
        GeometryReader { g in
            let m = min(g.size.width, g.size.height)
            let ink = Theme.navy
            let wink = goal == .wink || goal == .cheeky
            let closed = goal == .sleepy
            let look: CGFloat = goal == .peek ? CGFloat(sin(time * 2.5) >= 0 ? 1 : -1) * m * 0.05 : 0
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
                    eye(m: m, closed: closed || wink, look: look, ink: ink)
                    eye(m: m, closed: closed, look: look, ink: ink)
                }
                .offset(y: -m * 0.1)
                // Mouth
                mouth(m: m, ink: ink)
                    .offset(y: m * 0.22)
                if closed {
                    Text("z z")
                        .font(.system(size: m * 0.16, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                        .outlined(ink, width: 2)
                        .offset(x: m * 0.42, y: -m * 0.42 - CGFloat(sin(time * 2)) * m * 0.03)
                }
                if goal == .peek {
                    Image(systemName: "arrow.left.and.right")
                        .font(.system(size: m * 0.16, weight: .black))
                        .foregroundStyle(.white)
                        .offset(y: -m * 0.56)
                }
            }
            .frame(width: m, height: m)
            .rotationEffect(.degrees(goal == .tilt ? 22 * sin(time * 2.2).polarity : 0))
            .animation(.spring(response: 0.35, dampingFraction: 0.6), value: goal == .tilt ? sin(time * 2.2).polarity : 0)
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
        switch goal {
        case .bigO, .cheeky:
            Ellipse().fill(Color(red: 0.55, green: 0.1, blue: 0.2))
                .overlay(Ellipse().stroke(ink, lineWidth: m * 0.03))
                .frame(width: m * 0.2, height: m * 0.26)
        case .sleepy:
            Capsule().fill(ink).frame(width: m * 0.12, height: m * 0.03)
        default:
            Smile()
                .stroke(ink, style: StrokeStyle(lineWidth: m * 0.04, lineCap: .round))
                .frame(width: m * 0.32, height: m * 0.12)
        }
    }
}

private extension Double {
    var polarity: Double { self >= 0 ? 1 : -1 }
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
