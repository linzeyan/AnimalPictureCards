import AVFoundation

/// Animal sounds from the bundle, names through the system speech voices (offline,
/// nothing to license). Each `play` suspends until its audio ends or `stop` is called.
@MainActor
final class SystemStepPlayer: NSObject, StepPlaying {
    private let synthesizer = AVSpeechSynthesizer()
    private var audioPlayer: AVAudioPlayer?
    private var pending: CheckedContinuation<Void, Never>?
    /// Identifies the utterance or player `pending` waits on. A stopped utterance still
    /// reports didCancel later; without this check that late callback would end the
    /// next animal's step the moment it starts.
    private var pendingSource: ObjectIdentifier?
    private var voices: [String: AVSpeechSynthesisVoice] = [:]
    private let bundle: Bundle

    init(bundle: Bundle = .main) {
        self.bundle = bundle
        super.init()
        synthesizer.delegate = self
    }

    /// .playback so the sounds play with the silent switch on: children's iPads are
    /// often left muted, and a silent animal looks like a broken app.
    static func configureAudioSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
    }

    func canPlay(_ step: PlaybackStep, for animal: Animal) -> Bool {
        step != .sound || soundURL(for: animal) != nil
    }

    func play(_ step: PlaybackStep, for animal: Animal) async {
        finishPending()
        await withCheckedContinuation { continuation in
            pending = continuation
            switch step {
            case .sound: startSound(for: animal)
            case .chinese: speak(animal.spokenZh, language: "zh-TW")
            case .english: speak(animal.en, language: "en-US")
            case .japanese: speak(animal.ja, language: "ja-JP")
            case .portuguese: speak(animal.pt, language: "pt-BR")
            case .french: speak(animal.fr, language: "fr-FR")
            case .spanish: speak(animal.es, language: "es-ES")
            case .korean: speak(animal.ko, language: "ko-KR")
            }
        }
    }

    func stop() {
        audioPlayer?.stop()
        audioPlayer = nil
        if synthesizer.isSpeaking { synthesizer.stopSpeaking(at: .immediate) }
        finishPending()
    }

    private func soundURL(for animal: Animal) -> URL? {
        Catalog.soundURL(for: animal, in: bundle)
    }

    private func startSound(for animal: Animal) {
        guard let url = soundURL(for: animal), let player = try? AVAudioPlayer(contentsOf: url) else {
            finishPending()
            return
        }
        try? AVAudioSession.sharedInstance().setActive(true)
        player.delegate = self
        audioPlayer = player
        pendingSource = ObjectIdentifier(player)
        if !player.play() { finishPending() }
    }

    private func speak(_ text: String, language: String) {
        try? AVAudioSession.sharedInstance().setActive(true)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice(for: language)
        // A little slower than adult speech, for children still learning the word.
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.85
        pendingSource = ObjectIdentifier(utterance)
        synthesizer.speak(utterance)
    }

    private func voice(for language: String) -> AVSpeechSynthesisVoice? {
        if let cached = voices[language] { return cached }
        let voice = AVSpeechSynthesisVoice(language: language)
        voices[language] = voice
        return voice
    }

    private func finishPending() {
        pending?.resume()
        pending = nil
        pendingSource = nil
    }

    private func finish(from source: ObjectIdentifier) {
        if source == pendingSource { finishPending() }
    }
}

// The delegates may call back off the main thread; hop over before touching state.
extension SystemStepPlayer: AVSpeechSynthesizerDelegate, AVAudioPlayerDelegate {
    nonisolated func speechSynthesizer(_: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let source = ObjectIdentifier(utterance)
        Task { @MainActor in self.finish(from: source) }
    }

    nonisolated func speechSynthesizer(_: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        let source = ObjectIdentifier(utterance)
        Task { @MainActor in self.finish(from: source) }
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully _: Bool) {
        let source = ObjectIdentifier(player)
        Task { @MainActor in self.finish(from: source) }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error _: Error?) {
        let source = ObjectIdentifier(player)
        Task { @MainActor in self.finish(from: source) }
    }
}
