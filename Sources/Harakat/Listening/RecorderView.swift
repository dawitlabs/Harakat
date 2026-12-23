import HarakatCore
import HarakatShared
import SwiftUI

struct RecorderView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        SheetStack {
            ScrollView {
                VStack(spacing: Space.section) {
                    if let item = model.currentItem, model.session?.phase == .feedback || model.session?.phase == .reveal {
                        LetterView(text: item.arabic).frame(height: 160)
                        Text(verbatim: item.romanised).display(40)
                        TimingStrip(segments: item.reading.bars)
                    }
                    controls
                    Text("Listen for which part you hold. Harakat doesn’t score your voice, and the recording is deleted when you close this.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(Space.margin)
                .readableWidth()
            }
            .background(Color.ground.ignoresSafeArea())
            .navigationTitle("Record yourself")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .onDisappear { model.recorder.discard() }
    }

    @ViewBuilder
    private var controls: some View {
        switch model.recorder.status {
        case .empty:
            recordButton("Record")
        case .recording:
            Button("Stop", systemImage: "stop.fill") { model.recorder.stopRecording() }.buttonStyle(PrimaryButtonStyle())
            Text("Recording. It stops by itself after ten seconds.").font(.subheadline)
        case .recorded, .playing:
            let isPlaying = model.recorder.status == .playing
            Button(isPlaying ? "Stop" : "Play it back", systemImage: isPlaying ? "stop.fill" : "play.fill") {
                isPlaying ? model.recorder.stopPlaying() : model.recorder.play()
            }
            .buttonStyle(PrimaryButtonStyle())
            Button("Record again", systemImage: "mic") { Task { await model.recorder.record() } }
                .buttonStyle(QuietButtonStyle())
            Button("Delete recording", role: .destructive) { model.recorder.discard() }
                .frame(minHeight: Space.hitTarget)
        case .denied:
            Text("Harakat can’t use the microphone. You can allow it in iPhone Settings. Everything else works without it.")
            Button("Open iPhone Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(QuietButtonStyle())
        case .failed(let message):
            Text(verbatim: message)
            recordButton("Try again")
        }
    }

    private func recordButton(_ title: String) -> some View {
        Button(title, systemImage: "mic.fill") {
            model.stopSensoryOutput()
            Task { await model.recorder.record() }
        }
        .buttonStyle(PrimaryButtonStyle())
    }
}
