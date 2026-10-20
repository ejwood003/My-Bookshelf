import AVFoundation
import Foundation

/// Short sound effects. The page turn is a recording bundled with the app; the rest are
/// synthesised in code.
final class SoundEffects {
    enum Effect: Hashable {
        /// A recorded page turn, played when a card flips or the deck moves to another book.
        case pageFlip
        /// A rising four-note chime, played when a book lands on the Finished shelf.
        case celebration
        /// A party popper going off, played when a book is finished from the Progress screen.
        case confetti
        /// One note of a rising scale, played as the reading slider moves. Step 0 is the
        /// lowest note and `progressToneSteps` the highest.
        case progressTone(step: Int)
    }

    static let shared = SoundEffects()
    /// The slider's scale climbs one semitone per step, two octaves from empty to finished.
    static let progressToneSteps = 24
    private static let pageTurnRecording = "freesound_community-pageturn-102978"
    private static let enabledKey = "soundEffectsEnabled"
    private static let sampleRate = 44_100.0

    /// AVAudioEngine rather than AVAudioPlayer: on iOS 27 AVAudioPlayer re-activates the
    /// session synchronously on the main thread every time it prepares or replays.
    private let engine = AVAudioEngine()
    private var buffers: [Effect: AVAudioPCMBuffer] = [:]
    private var voices: [Voice: AVAudioPlayerNode] = [:]

    /// Each kind of sound has its own player node so different sounds can overlap. Slider
    /// notes rotate through a few nodes so a quick drag doesn't cut each note off.
    private enum Voice: Hashable {
        case pageFlip, celebration, confetti
        case tone(Int)
    }
    private static let toneVoiceCount = 3
    private var nextToneVoice = 0

    private enum SessionState { case inactive, activating, active }
    private var session: SessionState = .inactive
    /// The effect asked for while the session was still starting, played once it's ready.
    private var waitingEffect: Effect?

    var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: Self.enabledKey) }
    }

    private init() {
        #if os(iOS)
        // Ambient so the effects mix with the reader's music and respect the silent switch.
        try? AVAudioSession.sharedInstance().setCategory(.ambient)
        #endif
    }

    /// Starts the audio session without blocking the main thread. Players left to start it
    /// themselves do so synchronously, which can stall the UI.
    func activate() {
        #if os(iOS)
        guard isEnabled, session == .inactive else { return }
        session = .activating
        Task {
            let activated = (try? await AVAudioSession.sharedInstance().activate(options: [])) ?? false
            session = activated ? .active : .inactive
            if activated, let effect = waitingEffect {
                waitingEffect = nil
                play(effect)
            }
        }
        #endif
    }

    func play(_ effect: Effect) {
        guard isEnabled else { return }

        #if os(iOS)
        guard session == .active else {
            waitingEffect = effect
            activate()
            return
        }
        #endif

        if buffers[effect] == nil {
            buffers[effect] = Self.makeBuffer(for: effect)
        }
        guard let buffer = buffers[effect] else { return }

        guard let node = voice(for: effect, format: buffer.format) else { return }
        do {
            if !engine.isRunning {
                try engine.start()
            }
            node.stop()
            node.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
            try node.playAudio()
        } catch {
            return
        }
    }

    /// The node for this effect, attached to the engine the first time it's needed.
    private func voice(for effect: Effect, format: AVAudioFormat) -> AVAudioPlayerNode? {
        let key: Voice
        switch effect {
        case .pageFlip: key = .pageFlip
        case .celebration: key = .celebration
        case .confetti: key = .confetti
        case .progressTone:
            key = .tone(nextToneVoice)
            nextToneVoice = (nextToneVoice + 1) % Self.toneVoiceCount
        }

        if let node = voices[key] { return node }
        let node = AVAudioPlayerNode()
        engine.attach(node)
        do {
            try engine.connectNode(node, to: engine.mainMixerNode, format: format)
        } catch {
            engine.detach(node)
            return nil
        }
        voices[key] = node
        return node
    }

    private static func makeBuffer(for effect: Effect) -> AVAudioPCMBuffer? {
        switch effect {
        case .pageFlip: recordedBuffer(named: pageTurnRecording)
        case .celebration: buffer(from: chimeSamples())
        case .confetti: buffer(from: confettiSamples())
        case .progressTone(let step): buffer(from: toneSamples(step: min(max(step, 0), progressToneSteps)))
        }
    }

    private static func recordedBuffer(named name: String) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3"),
              let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: buffer)) != nil
        else { return nil }
        return buffer
    }

    private static func buffer(from samples: [Float]) -> AVAudioPCMBuffer? {
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0]
        else { return nil }
        buffer.frameLength = buffer.frameCapacity
        for (index, sample) in samples.enumerated() {
            channel[index] = sample
        }
        return buffer
    }

    // MARK: Synthesis

    /// C–E–G–C, each note ringing out with a little second harmonic for warmth.
    private static func chimeSamples() -> [Float] {
        let notes = [523.25, 659.25, 783.99, 1046.5]
        let spacing = 0.09
        let ring = 0.75
        let count = Int(sampleRate * (spacing * Double(notes.count - 1) + ring))
        var output = [Float](repeating: 0, count: count)

        for (noteIndex, frequency) in notes.enumerated() {
            let start = Int(sampleRate * spacing * Double(noteIndex))
            for offset in 0..<Int(sampleRate * ring) where start + offset < count {
                let t = Double(offset) / sampleRate
                let envelope = exp(-t * 6) * min(t / 0.005, 1)
                let tone = sin(2 * .pi * frequency * t) + 0.3 * sin(4 * .pi * frequency * t)
                output[start + offset] += Float(tone * envelope * 0.2)
            }
        }
        return output
    }

    /// A popper: a sharp pop with a falling thump under it, then rustling paper and a shower
    /// of tiny glints that thins out as the confetti settles.
    private static func confettiSamples() -> [Float] {
        let duration = 1.4
        let count = Int(sampleRate * duration)
        var random = SeededRandom(seed: 0xC0FE77)
        var output = [Float](repeating: 0, count: count)

        var crackFilter: Float = 0
        var phase = 0.0
        for index in 0..<Int(sampleRate * 0.15) {
            let t = Double(index) / sampleRate
            let noise = Float.random(in: -1...1, using: &random)
            crackFilter += (noise - crackFilter) * 0.35
            let frequency = 55 + 160 * exp(-t * 18)
            phase += 2 * .pi * frequency / sampleRate
            let attack = min(t / 0.001, 1)
            output[index] += crackFilter * Float(exp(-t * 60) * attack) * 0.8
            output[index] += Float(sin(phase) * exp(-t * 30) * attack) * 0.6
        }

        var bright: Float = 0
        var dull: Float = 0
        let showerStart = Int(sampleRate * 0.04)
        for index in showerStart..<count {
            let t = Double(index - showerStart) / sampleRate
            let noise = Float.random(in: -1...1, using: &random)
            bright += (noise - bright) * 0.7
            dull += (noise - dull) * 0.08
            let envelope = min(t / 0.06, 1) * exp(-t * 3.2)
            output[index] += (bright - dull) * Float(envelope) * 0.45
        }

        for _ in 0..<40 {
            // Most glints land early; a few straggle in.
            let start = 0.05 + pow(Double.random(in: 0...1, using: &random), 1.8) * 1.05
            let frequency = Double.random(in: 2_200...5_500, using: &random)
            let decay = Double.random(in: 25...60, using: &random)
            let loudness = Double.random(in: 0.15...0.35, using: &random) * exp(-start)
            let first = Int(start * sampleRate)
            for offset in 0..<Int(6 / decay * sampleRate) where first + offset < count {
                let t = Double(offset) / sampleRate
                let envelope = exp(-t * decay) * min(t / 0.002, 1)
                output[first + offset] += Float(sin(2 * .pi * frequency * t) * envelope * loudness)
            }
        }
        return normalized(output, peak: 0.7)
    }

    /// A short, soft note: G4 at step 0, rising a semitone per step.
    private static func toneSamples(step: Int) -> [Float] {
        let frequency = 392 * pow(2, Double(step) / 12)
        let count = Int(sampleRate * 0.16)
        return (0..<count).map { index in
            let t = Double(index) / sampleRate
            let envelope = exp(-t * 26) * min(t / 0.004, 1)
            let tone = sin(2 * .pi * frequency * t) + 0.25 * sin(4 * .pi * frequency * t)
            return Float(tone * envelope * 0.16)
        }
    }

    private static func normalized(_ samples: [Float], peak: Float) -> [Float] {
        let loudest = samples.map(abs).max() ?? 0
        guard loudest > 0 else { return samples }
        return samples.map { $0 * peak / loudest }
    }
}
