import SwiftUI

/// Draws shapes, skeletons and hit glows into a SwiftUI Canvas. Coordinates are normalized 0...1.
enum SceneDrawer {
    static func pt(_ p: CGPoint, _ size: CGSize) -> CGPoint { CGPoint(x: p.x * size.width, y: p.y * size.height) }

    static func rect(_ r: CGRect, _ size: CGSize) -> CGRect {
        CGRect(x: r.minX * size.width, y: r.minY * size.height, width: r.width * size.width, height: r.height * size.height)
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
