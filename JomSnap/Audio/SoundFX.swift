import AVFoundation

/// Small synthesized sound effects, so the app ships without audio files.
final class SoundFX {
    static let shared = SoundFX()

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private let speech = AVSpeechSynthesizer()

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        for _ in 0..<4 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        try? engine.start()
    }

    enum Wave { case sine, square, noise }

    private func tone(from f0: Double, to f1: Double, duration: Double, volume: Float = 0.3, wave: Wave = .sine) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(duration * format.sampleRate)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = frames
        var phase = 0.0
        let sr = format.sampleRate
        for i in 0..<Int(frames) {
            let t = Double(i) / Double(frames)
            let f = f0 + (f1 - f0) * t
            phase += 2 * .pi * f / sr
            var s: Double
            switch wave {
            case .sine: s = sin(phase)
            case .square: s = sin(phase) >= 0 ? 0.6 : -0.6
            case .noise: s = Double.random(in: -1...1)
            }
            let attack = min(1, t * 40)
            let release = min(1, (1 - t) * 8)
            data[i] = Float(s * attack * release) * volume
        }
        return buf
    }

    private func play(_ buf: AVAudioPCMBuffer?) {
        guard let buf else { return }
        if !engine.isRunning { try? engine.start() }
        let p = players[next]
        next = (next + 1) % players.count
        p.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !p.isPlaying { p.play() }
    }

    /// Rising warning sound during the telegraph beat.
    func riser(duration: Double) { play(tone(from: 300, to: 900, duration: max(0.3, duration), volume: 0.18)) }
    func tick() { play(tone(from: 1200, to: 1200, duration: 0.05, volume: 0.2, wave: .square)) }
    func shutter() {
        play(tone(from: 0, to: 0, duration: 0.06, volume: 0.5, wave: .noise))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { self.play(self.tone(from: 0, to: 0, duration: 0.09, volume: 0.4, wave: .noise)) }
    }
    func hit() { play(tone(from: 380, to: 120, duration: 0.35, volume: 0.35, wave: .square)) }
    func good() { play(tone(from: 660, to: 990, duration: 0.18, volume: 0.25)) }
    func chime() {
        play(tone(from: 880, to: 880, duration: 0.15, volume: 0.25))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { self.play(self.tone(from: 1320, to: 1320, duration: 0.25, volume: 0.25)) }
    }

    /// Rhythm Dodge: a kick drum on every beat, a higher click on the first of each bar.
    func beat(accent: Bool) {
        play(tone(from: 150, to: 45, duration: 0.14, volume: 0.45))
        if accent { play(tone(from: 1800, to: 1800, duration: 0.04, volume: 0.15, wave: .square)) }
    }

    func say(_ text: String, malay: Bool = false) {
        let u = AVSpeechUtterance(string: text)
        u.voice = (malay ? AVSpeechSynthesisVoice(language: "ms-MY") : nil) ?? AVSpeechSynthesisVoice(language: "en-GB")
        u.rate = 0.52
        u.pitchMultiplier = 1.15
        speech.speak(u)
    }
}
