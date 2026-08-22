import AVFoundation

/// Tiny procedural sound engine — synthesizes every effect from oscillators
/// and noise, so the game ships with zero audio assets.
final class SoundPlayer {

    static let shared = SoundPlayer()

    var enabled: Bool {
        didSet { UserDefaults.standard.set(enabled, forKey: "rollpop.sound") }
    }

    private let eng = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var format: AVAudioFormat?
    private var prepared = false

    private init() {
        enabled = UserDefaults.standard.object(forKey: "rollpop.sound") as? Bool ?? true
    }

    private func prepare() {
        guard !prepared else { return }
        prepared = true
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 2)
        guard let format else { return }
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            eng.attach(p)
            eng.connect(p, to: eng.mainMixerNode, format: format)
            players.append(p)
        }
        try? eng.start()
    }

    // MARK: - Synthesis core

    /// Render a short tone with exponential decay. Optional frequency slide
    /// and harmonic stack give each blip its character.
    private func tone(freq: Double,
                      slideTo: Double? = nil,
                      duration: Double,
                      volume: Float,
                      harmonics: [(Double, Double)] = [(1, 1)]) {
        prepare()
        guard enabled, eng.isRunning, let format,
              let buf = AVAudioPCMBuffer(pcmFormat: format,
                                         frameCapacity: AVAudioFrameCount(44100 * duration)) else { return }
        let n = Int(buf.frameCapacity)
        buf.frameLength = AVAudioFrameCount(n)
        guard let data = buf.floatChannelData else { return }
        for i in 0..<n {
            let t = Double(i) / 44100.0
            let prog = t / duration
            let fNow = slideTo.map { freq * pow($0 / freq, prog) } ?? freq
            var s = 0.0
            for (mult, amp) in harmonics { s += amp * sin(2 * .pi * fNow * mult * t) }
            let attack = min(1, t / 0.004)
            data[0][i] = Float(s) * Float(attack * exp(-6 * prog))
        }
        memcpy(data[1], data[0], n * MemoryLayout<Float>.size)
        play(buf, volume: volume)
    }

    /// Filtered noise burst — used for explosions.
    private func noise(duration: Double, volume: Float, decay: Double = 9) {
        prepare()
        guard enabled, eng.isRunning, let format,
              let buf = AVAudioPCMBuffer(pcmFormat: format,
                                         frameCapacity: AVAudioFrameCount(44100 * duration)) else { return }
        let n = Int(buf.frameCapacity)
        buf.frameLength = AVAudioFrameCount(n)
        guard let data = buf.floatChannelData else { return }
        var last: Float = 0
        for i in 0..<n {
            let prog = Double(i) / Double(n)
            let white = Float.random(in: -1...1)
            last = last * 0.82 + white * 0.18   // cheap low-pass
            data[0][i] = last * Float(exp(-decay * prog))
        }
        memcpy(data[1], data[0], n * MemoryLayout<Float>.size)
        play(buf, volume: volume)
    }

    private func play(_ buf: AVAudioPCMBuffer, volume: Float) {
        let p = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        p.volume = min(volume, 1)
        p.scheduleBuffer(buf, at: nil, options: .interrupts)
        if !p.isPlaying { p.play() }
    }

    // MARK: - Game sounds

    func twist() {
        tone(freq: 640, slideTo: 430, duration: 0.07, volume: 0.18, harmonics: [(1, 1), (2, 0.25)])
    }

    func uiTap() {
        tone(freq: 880, duration: 0.05, volume: 0.14)
    }

    /// Rising pentatonic ladder — one step per cascade wave.
    func pop(cascadeLevel: Int, big: Bool) {
        let steps = [0, 2, 4, 7, 9]
        let idx = max(0, min(cascadeLevel - 1, 9))
        let semitones = Double(steps[idx % 5] + 12 * (idx / 5))
        let f = 523.25 * pow(2, semitones / 12)
        tone(freq: f, duration: 0.15, volume: big ? 0.34 : 0.26, harmonics: [(1, 1), (2, 0.35)])
        if big {
            tone(freq: f * 1.5, duration: 0.20, volume: 0.18)
        }
    }

    func bomb() {
        noise(duration: 0.30, volume: 0.45)
        tone(freq: 150, slideTo: 42, duration: 0.32, volume: 0.5)
    }

    private func delayedNote(_ f: Double, after: TimeInterval, dur: Double = 0.22) {
        DispatchQueue.main.asyncAfter(deadline: .now() + after) { [weak self] in
            self?.tone(freq: f, duration: dur, volume: 0.28, harmonics: [(1, 1), (2, 0.2)])
        }
    }

    func gameOver() {
        delayedNote(494, after: 0)
        delayedNote(392, after: 0.18)
        delayedNote(294, after: 0.36)
    }

    func fanfare() {
        delayedNote(523, after: 0)
        delayedNote(659, after: 0.12)
        delayedNote(784, after: 0.24)
        delayedNote(1047, after: 0.36, dur: 0.3)
    }

    func reshuffle() {
        tone(freq: 300, slideTo: 700, duration: 0.18, volume: 0.16, harmonics: [(1, 1)])
    }
}
