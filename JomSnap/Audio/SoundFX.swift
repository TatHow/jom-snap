import AVFoundation

/// Small synthesized sound effects (the music is in `Music`). Each sound is built once and reused, so playing
/// one doesn't compute samples on the main thread.
final class SoundFX {
    static let shared = SoundFX()

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private let speech = AVSpeechSynthesizer()
    private let announcerDuck = AnnouncerDuck()
    private let synthQueue = DispatchQueue(label: "jomsnap.sfx", qos: .userInitiated)
    /// The engine wouldn't start last time, so the log notes it once rather than for every sound.
    private var startFailed = false

    enum Wave { case sine, square, noise }

    /// One synthesized sound: a sweep from f0 to f1 Hz.
    private struct Recipe: Hashable {
        let f0: Double, f1: Double, duration: Double
        let volume: Float
        var wave: Wave = .sine
    }

    private static let tickSound = Recipe(f0: 1200, f1: 1200, duration: 0.05, volume: 0.2, wave: .square)
    private static let shutterA = Recipe(f0: 0, f1: 0, duration: 0.06, volume: 0.5, wave: .noise)
    private static let shutterB = Recipe(f0: 0, f1: 0, duration: 0.09, volume: 0.4, wave: .noise)
    private static let hitSound = Recipe(f0: 380, f1: 120, duration: 0.35, volume: 0.35, wave: .square)
    private static let goodSound = Recipe(f0: 660, f1: 990, duration: 0.18, volume: 0.25)
    private static let chimeA = Recipe(f0: 880, f1: 880, duration: 0.15, volume: 0.25)
    private static let chimeB = Recipe(f0: 1320, f1: 1320, duration: 0.25, volume: 0.25)
    private static let kick = Recipe(f0: 150, f1: 45, duration: 0.14, volume: 0.45)
    private static let click = Recipe(f0: 1800, f1: 1800, duration: 0.04, volume: 0.15, wave: .square)
    private static let fixed = [tickSound, shutterA, shutterB, hitSound, goodSound, chimeA, chimeB, kick, click]

    /// Every fixed sound, built once at launch. The riser's length changes every round, so it isn't here.
    private var cache: [Recipe: AVAudioPCMBuffer] = [:]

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
        // Folding the iPhone Duo, AirPlay and headphones change the audio hardware, which stops the engine.
        // Stop the players too, so the next sound starts its player again from a clean state.
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                               queue: .main) { [weak self] _ in
            self?.players.forEach { $0.stop() }
        }
        speech.delegate = announcerDuck
        for r in Self.fixed { cache[r] = Self.synth(format: format, r) }
    }

    private func sound(_ r: Recipe) -> AVAudioPCMBuffer? {
        if let b = cache[r] { return b }
        let b = Self.synth(format: format, r)
        cache[r] = b
        return b
    }

    private static func synth(format: AVAudioFormat, _ r: Recipe) -> AVAudioPCMBuffer? {
        let (f0, f1, duration, volume, wave) = (r.f0, r.f1, r.duration, r.volume, r.wave)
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
        // Starting a player while the engine is stopped raises an exception that ends the app, and the engine
        // stops whenever the audio hardware changes (see init). If it won't start again, skip the sound.
        if !engine.isRunning {
            engine.prepare()
            do {
                try engine.start()
                startFailed = false
            } catch {
                if !startFailed { Diagnostics.log("Sound effects: the audio engine won't start (\(error.localizedDescription))") }
                startFailed = true
                return
            }
        }
        let p = players[next]
        next = (next + 1) % players.count
        p.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !p.isPlaying { p.play() }
    }

    /// Rising warning sound during the telegraph beat. Its length changes every round, so it is built off the
    /// main thread each time (a few milliseconds) and played when ready.
    func riser(duration: Double) {
        let format = self.format
        synthQueue.async {
            let buf = Self.synth(format: format, Recipe(f0: 300, f1: 900, duration: max(0.3, duration), volume: 0.18))
            DispatchQueue.main.async { self.play(buf) }
        }
    }
    func tick() { play(sound(Self.tickSound)) }
    func shutter() {
        play(sound(Self.shutterA))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { self.play(self.sound(Self.shutterB)) }
    }
    func hit() { play(sound(Self.hitSound)) }
    func good() { play(sound(Self.goodSound)) }
    func chime() {
        play(sound(Self.chimeA))
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { self.play(self.sound(Self.chimeB)) }
    }

    /// Rhythm Dodge: a kick drum on every beat, a higher click on the first of each bar.
    func beat(accent: Bool) {
        play(sound(Self.kick))
        if accent { play(sound(Self.click)) }
    }

    func say(_ text: String, malay: Bool = false) {
        let u = AVSpeechUtterance(string: text)
        u.voice = (malay ? AVSpeechSynthesisVoice(language: "ms-MY") : nil) ?? AVSpeechSynthesisVoice(language: "en-GB")
        u.rate = 0.52
        u.pitchMultiplier = 1.15
        speech.speak(u)
    }
}

/// Lowers the music while the announcer speaks, so "Go!" and "Clean!" are heard over it.
private final class AnnouncerDuck: NSObject, AVSpeechSynthesizerDelegate {
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) { duck(true) }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        duck(synthesizer.isSpeaking)
    }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        duck(synthesizer.isSpeaking)
    }

    private func duck(_ on: Bool) { DispatchQueue.main.async { Music.shared.duckForVoice(on) } }
}
