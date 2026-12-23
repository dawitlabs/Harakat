import HarakatCore
import SwiftUI

struct TopicPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Topic.allCases) { topic in
                Button {
                    dismiss()
                    if topic != model.session?.topic { model.startSet(topic) }
                } label: {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: topic.title).font(.body.weight(.medium))
                            Text(verbatim: topic.preview).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        ArabicText(topic.sample, size: 26)
                        Image(systemName: "checkmark")
                            .foregroundStyle(Color.harakatAccent)
                            .opacity(topic == model.session?.topic ? 1 : 0)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(topic == model.session?.topic ? .isSelected : [])
            }
            .listStyle(.plain)
            .navigationTitle("Choose a lesson")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct PlusTray: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if canBuild {
                    row("Build with marks", "character.cursor.ibeam") {
                        dismiss()
                        model.updateDraft { $0.mode = .building }
                    }
                }
                row("Listening practice", "headphones") { model.sheet = .listening }
                row("Letter chart", "tablecells") { model.sheet = .letterChart }
                row("Saved examples", "bookmark") { model.sheet = .savedPicker }
                row("Paste Arabic", "doc.on.clipboard") { model.sheet = .pasteWord }
                row("Import plain text", "doc.text") { model.sheet = .importText }
                if WordScanner.isSupported {
                    row("Scan a printed word", "text.viewfinder") { model.sheet = .scan }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Tools")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var canBuild: Bool {
        guard let session = model.session, let item = model.currentItem else { return false }
        return item.acceptsBuiltAnswer && (session.phase == .prompt || session.phase == .retry)
    }

    private func row(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .frame(maxWidth: .infinity, minHeight: Space.hitTarget, alignment: .leading)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
