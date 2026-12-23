import AVFoundation
import Observation

@Observable
final class DeviceVoice: NSObject {
    enum Status: Equatable { case idle, speaking(String), paused(String) }

    private(set) var status: Status = .idle

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var observers: [Task<Void, Never>] = []

    override init() {
        super.init()
        synthesizer.delegate = self
        observers = AudioEvents.onInterruption { [weak self] in self?.stop() }
    }

    var arabicVoice: AVSpeechSynthesisVoice? {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("ar") }
            .max { $0.quality.rawValue < $1.quality.rawValue }
    }

    func speak(_ text: String, rate: Double) {
        guard let voice = arabicVoice else { return }
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = Float(rate)
        status = .speaking(text)
        synthesizer.speak(utterance)
    }

    func togglePause() {
        switch status {
        case .speaking(let text):
            synthesizer.pauseSpeaking(at: .immediate)
            status = .paused(text)
        case .paused(let text):
            synthesizer.continueSpeaking()
            status = .speaking(text)
        case .idle:
            break
        }
    }

    func stop() {
        guard status != .idle else { return }
        synthesizer.stopSpeaking(at: .immediate)
        status = .idle
    }
}

extension DeviceVoice: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let finished = utterance.speechString
        Task { @MainActor in
            if case .speaking(finished) = self.status { self.status = .idle }
        }
    }
}
