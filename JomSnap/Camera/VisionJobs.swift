import CoreImage
import CoreImage.CIFilterBuiltins
import Vision
import UIKit

/// Heavier Vision work that only runs at specific moments (snapshot, onboarding).
enum VisionJobs {
    private static let ciContext = CIContext(options: [.cacheIntermediates: false])

    /// Sampled outline points (normalized, top-left origin) for each player, from person instance masks.
    static func personOutlines(image: CGImage, poses: [Int: Pose]) -> [Int: [CGPoint]] {
        guard !poses.isEmpty else { return [:] }
        let request = VNGeneratePersonInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        do { try handler.perform([request]) } catch { return [:] }
        guard let observation = request.results?.first else { return [:] }

        let buffer = observation.instanceMask
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return [:] }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let bpr = CVPixelBufferGetBytesPerRow(buffer)
        guard w > 0, h > 0 else { return [:] }
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        var byLabel: [UInt8: [CGPoint]] = [:]
        let step = max(1, w / 160)
        var y = 0
        while y < h {
            var x = 0
            while x < w {
                let v = ptr[y * bpr + x]
                if v != 0 {
                    byLabel[v, default: []].append(CGPoint(x: (CGFloat(x) + 0.5) / CGFloat(w), y: (CGFloat(y) + 0.5) / CGFloat(h)))
                }
                x += step
            }
            y += step
        }

        func label(at p: CGPoint) -> UInt8 {
            let x = min(w - 1, max(0, Int(p.x * CGFloat(w))))
            let y = min(h - 1, max(0, Int(p.y * CGFloat(h))))
            return ptr[y * bpr + x]
        }

        var result: [Int: [CGPoint]] = [:]
        let anchors: [Joint] = [.neck, .root, .leftShoulder, .rightShoulder, .leftHip, .rightHip, .nose]
        for (pid, pose) in poses {
            var votes: [UInt8: Int] = [:]
            for j in anchors {
                if let p = pose[j] {
                    let l = label(at: p)
                    if l != 0 { votes[l, default: 0] += 1 }
                }
            }
            if let best = votes.max(by: { $0.value < $1.value })?.key {
                result[pid] = byLabel[best] ?? []
            }
        }
        return result
    }

    struct FaceFind {
        let playerID: Int
        let quality: Float
        let avatar: CGImage
    }

    /// Finds faces, matches them to players by nose position, scores sharpness, and makes cartoon avatars.
    static func captureFaces(image: CGImage, poses: [Int: Pose]) -> [FaceFind] {
        guard !poses.isEmpty else { return [] }
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        let rects = VNDetectFaceRectanglesRequest()
        do { try handler.perform([rects]) } catch { return [] }
        guard let faces = rects.results, !faces.isEmpty else { return [] }

        let quality = VNDetectFaceCaptureQualityRequest()
        quality.inputFaceObservations = faces
        try? handler.perform([quality])
        let scored = quality.results ?? faces

        var finds: [FaceFind] = []
        var used = Set<Int>()
        let W = CGFloat(image.width), H = CGFloat(image.height)
        for face in scored {
            let bb = face.boundingBox
            let rect = CGRect(x: bb.minX, y: 1 - bb.maxY, width: bb.width, height: bb.height)
            let grown = rect.insetBy(dx: -rect.width * 0.4, dy: -rect.height * 0.4)
            guard let pid = poses.first(where: { !used.contains($0.key) && ($0.value.head.map { grown.contains($0) } ?? false) })?.key else { continue }
            used.insert(pid)

            let side = max(rect.width * W, rect.height * H) * 1.6
            let cx = rect.midX * W, cy = rect.midY * H
            var crop = CGRect(x: cx - side / 2, y: cy - side / 2, width: side, height: side)
            crop = crop.intersection(CGRect(x: 0, y: 0, width: W, height: H)).integral
            guard crop.width > 8, crop.height > 8, let cropped = image.cropping(to: crop) else { continue }
            let avatar = portrait(cropped) ?? cropped
            finds.append(FaceFind(playerID: pid, quality: face.faceCaptureQuality ?? 0.1, avatar: avatar))
        }
        return finds
    }

    /// Natural colors with light smoothing, for a clean sticker-style portrait.
    static func portrait(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        let smooth = CIFilter.noiseReduction()
        smooth.inputImage = input
        smooth.noiseLevel = 0.02
        smooth.sharpness = 0.5
        let color = CIFilter.colorControls()
        color.inputImage = smooth.outputImage ?? input
        color.saturation = 1.08
        color.contrast = 1.03
        guard let out = color.outputImage else { return nil }
        return ciContext.createCGImage(out, from: input.extent)
    }

    /// Posterized colors plus ink lines for a cartoon-style look.
    static func cartoon(_ image: CGImage) -> CGImage? {
        let input = CIImage(cgImage: image)
        let color = CIFilter.colorControls()
        color.inputImage = input
        color.saturation = 1.45
        color.contrast = 1.12
        color.brightness = 0.03
        let poster = CIFilter.colorPosterize()
        poster.inputImage = color.outputImage
        poster.levels = 6
        guard let base = poster.outputImage else { return nil }
        let lines = CIFilter.lineOverlay()
        lines.inputImage = input
        lines.edgeIntensity = 1.2
        lines.threshold = 0.15
        let out = lines.outputImage?.composited(over: base) ?? base
        return ciContext.createCGImage(out, from: input.extent)
    }
}
