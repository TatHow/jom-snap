import SwiftUI

/// Draws every on-screen shape (box characters, bubbles) for the camera world. Used live and in snapshots.
struct ShapesLayer: View {
    let items: [DrawItem]
    let size: CGSize
    let scale: CGFloat
    let time: Double
    var frozen = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                switch item {
                case let .box(r, solid, alpha, look):
                    BoxCharacter(look: look, solid: solid, time: time, frozen: frozen)
                        .opacity(alpha)
                        .frame(width: r.width * size.width, height: r.height * size.height)
                        .position(x: r.midX * size.width, y: r.midY * size.height)
                case let .target(center, radius, label, symbol, player, solid):
                    TargetView(label: label, symbol: symbol, color: PlayerPalette.color(player), solid: solid,
                               radius: radius * size.height, scale: scale, t: time)
                        .position(x: center.x * size.width, y: center.y * size.height)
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
