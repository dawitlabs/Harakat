import AVFoundation
import Observation

@Observable
final class VoiceRecorder {
    enum Status: Equatable {
        case empty, recording, recorded, playing, denied
        case failed(String)
    }

    static let limit: TimeInterval = 10

    private(set) var status: Status = .empty

    @ObservationIgnored var onRecordingChange: (Bool) -> Void = { _ in }
    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var ending: Task<Void, Never>?
    @ObservationIgnored private var observers: [Task<Void, Never>] = []

    private nonisolated static var folder: URL {
        FileManager.default.temporaryDirectory.appending(path: "recordings", directoryHint: .isDirectory)
    }

    nonisolated static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }

    func record() async {
        guard await AVAudioApplication.requestRecordPermission() else {
            status = .denied
            return
        }
        discard()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetoothHFP])
            try session.setActive(true)
            try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
            ]
            let recorder = try AVAudioRecorder(url: Self.folder.appending(path: "\(UUID().uuidString).m4a"), settings: settings)
            guard recorder.record(forDuration: Self.limit) else {
                fail("Recording didn’t start. Check that no other app is using the microphone.")
                return
            }
            self.recorder = recorder
            status = .recording
            onRecordingChange(true)
            observers = AudioEvents.onInterruption { [weak self] in
                self?.stopRecording()
                self?.stopPlaying()
            }
            finish(after: Self.limit) { $0.stopRecording() }
        } catch {
            fail("Recording didn’t start. Close other audio apps and try again.")
        }
    }

    func stopRecording() {
        guard status == .recording else { return }
        ending?.cancel()
        recorder?.stop()
        status = .recorded
        onRecordingChange(false)
    }

    func play() {
        guard let url = recorder?.url, status == .recorded || status == .playing else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            self.player = player
            player.play()
            status = .playing
            finish(after: player.duration) { $0.stopPlaying() }
        } catch {
            fail("That recording can’t be played. Record it again.")
        }
    }

    func stopPlaying() {
        guard status == .playing else { return }
        ending?.cancel()
        player?.stop()
        status = .recorded
    }

    func discard() {
        let wasActive = recorder != nil
        ending?.cancel()
        observers.forEach { $0.cancel() }
        observers = []
        player?.stop()
        player = nil
        recorder?.stop()
        recorder?.deleteRecording()
        recorder = nil
        if status == .recording { onRecordingChange(false) }
        if status != .denied { status = .empty }
        if wasActive { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }

    private func finish(after seconds: TimeInterval, _ action: @escaping (VoiceRecorder) -> Void) {
        ending?.cancel()
        ending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            action(self)
        }
    }

    private func fail(_ message: String) {
        discard()
        status = .failed(message)
    }
}
