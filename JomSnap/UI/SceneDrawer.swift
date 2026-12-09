import SwiftUI

/// Draws shapes, skeletons and hit glows into a SwiftUI Canvas. Coordinates are normalized 0...1.
enum SceneDrawer {
    static func pt(_ p: CGPoint, _ size: CGSize) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }

    static func rect(_ r: CGRect, _ size: CGSize) -> CGRect {
        CGRect(x: r.minX * size.width, y: r.minY * size.height, width: r.width * size.width, height: r.height * size.height)
    }

    static func drawItems(_ items: [DrawItem], in ctx: inout GraphicsContext, size: CGSize, durian: Bool) {
        for item in items {
            switch item {
            case let .box(r, solid, alpha):
                drawBox(rect(r, size), solid: solid, alpha: alpha, durian: durian, in: &ctx)
            case let .target(center, radius, label, _, player, solid):
                let c = pt(center, size)
                let rr = radius * size.height
                let circle = Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2))
                let color = PlayerPalette.color(player)
                ctx.fill(circle, with: .color(color.opacity(solid ? 0.45 : 0.15)))
                ctx.stroke(circle, with: .color(.white), style: StrokeStyle(lineWidth: max(2, rr * 0.08), dash: solid ? [] : [10, 8]))
                ctx.draw(Text(label).font(.system(size: max(10, rr * 0.32), weight: .heavy, design: .rounded)).foregroundColor(.white),
                         at: CGPoint(x: c.x, y: c.y + rr + max(8, rr * 0.25)))
            }
        }
    }

    private static func drawBox(_ r: CGRect, solid: Bool, alpha: Double, durian: Bool, in ctx: inout GraphicsContext) {
        let shape = Path(roundedRect: r, cornerRadius: 10)
        if !solid {
            ctx.fill(shape, with: .color(.white.opacity(0.08 * alpha)))
            ctx.stroke(shape, with: .color(.white.opacity(alpha)), style: StrokeStyle(lineWidth: 4, dash: [14, 10]))
            return
        }
        if durian {
            ctx.fill(shape, with: .color(Color(red: 0.47, green: 0.56, blue: 0.13).opacity(0.85)))
            var spikes = Path()
            let step: CGFloat = 26
            var y = r.minY + step / 2
            var row = 0
            while y < r.maxY - 6 {
                var x = r.minX + (row % 2 == 0 ? step / 2 : step)
                while x < r.maxX - 6 {
                    spikes.move(to: CGPoint(x: x, y: y - 8))
                    spikes.addLine(to: CGPoint(x: x + 7, y: y + 6))
                    spikes.addLine(to: CGPoint(x: x - 7, y: y + 6))
                    spikes.closeSubpath()
                    x += step
                }
                y += step
                row += 1
            }
            ctx.fill(spikes, with: .color(Color(red: 0.3, green: 0.36, blue: 0.05).opacity(0.9)))
            ctx.stroke(shape, with: .color(Color(red: 0.95, green: 0.85, blue: 0.3)), lineWidth: 4)
        } else {
            ctx.fill(shape, with: .linearGradient(Gradient(colors: [Color(red: 1, green: 0.3, blue: 0.35).opacity(0.8),
                                                                    Color(red: 1, green: 0.55, blue: 0.1).opacity(0.75)]),
                                                  startPoint: CGPoint(x: r.minX, y: r.minY), endPoint: CGPoint(x: r.maxX, y: r.maxY)))
            ctx.stroke(shape, with: .color(.white), lineWidth: 4)
        }
    }

    static func drawSkeleton(_ pose: Pose, color: Color, lineWidth: CGFloat, in ctx: inout GraphicsContext, size: CGSize) {
        var path = Path()
        for (a, b) in Joint.bones {
            guard let pa = pose[a], let pb = pose[b] else { continue }
            path.move(to: pt(pa, size))
            path.addLine(to: pt(pb, size))
        }
        ctx.stroke(path, with: .color(color.opacity(0.85)), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        for p in pose.points.values {
            let c = pt(p, size)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - lineWidth, y: c.y - lineWidth, width: lineWidth * 2, height: lineWidth * 2)), with: .color(.white))
        }
    }

    static func drawRing(_ pose: Pose, color: Color, progress: Double, in ctx: inout GraphicsContext, size: CGSize) {
        let b = rect(pose.bounds, size).insetBy(dx: -30, dy: -30)
        let ring = Path(ellipseIn: b)
        ctx.stroke(ring, with: .color(color), lineWidth: 6)
        if progress > 0 {
            var arc = Path()
            arc.addArc(center: CGPoint(x: b.midX, y: b.midY), radius: 1, startAngle: .degrees(-90),
                       endAngle: .degrees(-90 + 360 * progress), clockwise: false)
            let scaled = arc.applying(CGAffineTransform(translationX: b.midX, y: b.midY)
                .scaledBy(x: b.width / 2, y: b.height / 2)
                .translatedBy(x: -b.midX, y: -b.midY))
            ctx.stroke(scaled, with: .color(.white), lineWidth: 12)
        }
    }

    static func drawGlows(_ points: [CGPoint], color: Color, radius: CGFloat, in ctx: inout GraphicsContext, size: CGSize) {
        guard !points.isEmpty else { return }
        ctx.drawLayer { layer in
            layer.addFilter(.shadow(color: color, radius: radius))
            for p in points {
                let c = pt(p, size)
                layer.fill(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2)),
                           with: .color(color.opacity(0.9)))
            }
        }
    }
}
