import AVFoundation
import CoreImage
import Vision
import UIKit

/// Runs the camera at 1280x720 / 30 fps, tracks bodies on every frame and hands
/// back an upright, mirrored (for the front camera) image with poses in the same coordinates.
final class CameraManager: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    private let output = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "jomsnap.session")
    private let videoQueue = DispatchQueue(label: "jomsnap.video", qos: .userInteractive)
    private var input: AVCaptureDeviceInput?
    private var rotationCoordinator: AVCaptureDevice.RotationCoordinator?
    private var rotationObservation: NSKeyValueObservation?
    private let ciContext = CIContext(options: [.cacheIntermediates: false])
    private let poseRequest = VNDetectHumanBodyPoseRequest()
    private var frameCount = 0

    /// Called on the video queue: frame image, poses, and a light level (0...1) every 15 frames.
    var onFrame: ((CGImage, [Pose], Double?) -> Void)?

    /// -1 = follow the device; otherwise a fixed rotation in degrees.
    private var fixedRotation: CGFloat?

    func start(_ choice: CameraChoice, mirror: Bool, rotation: Int) {
        sessionQueue.async {
            self.fixedRotation = rotation >= 0 ? CGFloat(rotation) : nil
            self.configure(choice: choice, mirror: mirror)
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stop() {
        sessionQueue.async { if self.session.isRunning { self.session.stopRunning() } }
    }

    private func device(for choice: CameraChoice) -> AVCaptureDevice? {
        switch choice {
        case .front:
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        case .back:
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        case .ultraWide:
            return AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
                ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        }
    }

    private func configure(choice: CameraChoice, mirror: Bool) {
        session.beginConfiguration()
        if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }

        if let input { session.removeInput(input); self.input = nil }
        guard let device = device(for: choice) ?? AVCaptureDevice.default(for: .video),
              let newInput = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(newInput) else {
            session.commitConfiguration()
            return
        }
        session.addInput(newInput)
        input = newInput

        if !session.outputs.contains(output) {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: videoQueue)
            if session.canAddOutput(output) { session.addOutput(output) }
        }

        do {
            try device.lockForConfiguration()
            let fps = CMTime(value: 1, timescale: 30)
            let supports30 = device.activeFormat.videoSupportedFrameRateRanges.contains { $0.minFrameRate <= 30 && $0.maxFrameRate >= 30 }
            if supports30 {
                device.activeVideoMinFrameDuration = fps
                device.activeVideoMaxFrameDuration = fps
            }
            device.unlockForConfiguration()
        } catch {}

        if let conn = output.connection(with: .video), conn.isVideoMirroringSupported {
            conn.automaticallyAdjustsVideoMirroring = false
            conn.isVideoMirrored = mirror
        }
        session.commitConfiguration()

        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: nil)
        rotationCoordinator = coordinator
        applyRotation(coordinator.videoRotationAngleForHorizonLevelCapture)
        rotationObservation = coordinator.observe(\.videoRotationAngleForHorizonLevelCapture, options: [.new]) { [weak self] c, _ in
            let angle = c.videoRotationAngleForHorizonLevelCapture
            self?.sessionQueue.async { self?.applyRotation(angle) }
        }
    }

    private func applyRotation(_ auto: CGFloat) {
        let angle = fixedRotation ?? auto
        guard let conn = output.connection(with: .video), conn.isVideoRotationAngleSupported(angle) else { return }
        conn.videoRotationAngle = angle
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        var poses: [Pose] = []
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([poseRequest])
            poses = (poseRequest.results ?? []).compactMap { Pose(observation: $0) }
        } catch {}
        poses.sort { $0.height > $1.height }
        if poses.count > 6 { poses = Array(poses.prefix(6)) }

        let ci = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cg = ciContext.createCGImage(ci, from: ci.extent) else { return }

        frameCount += 1
        let light: Double? = frameCount % 15 == 0 ? Self.luminance(pixelBuffer) : nil
        onFrame?(cg, poses, light)
    }

    /// Rough average brightness of a BGRA frame, sampled sparsely.
    private static func luminance(_ pb: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return 1 }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb), bpr = CVPixelBufferGetBytesPerRow(pb)
        let ptr = base.assumingMemoryBound(to: UInt8.self)
        var total = 0.0, count = 0.0
        var y = 0
        while y < h {
            var x = 0
            while x < w {
                let o = y * bpr + x * 4
                let b = Double(ptr[o]), g = Double(ptr[o + 1]), r = Double(ptr[o + 2])
                total += 0.299 * r + 0.587 * g + 0.114 * b
                count += 1
                x += 24
            }
            y += 24
        }
        return count > 0 ? total / count / 255.0 : 1
    }
}
