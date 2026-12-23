import HarakatCore
import HarakatShared
import SwiftUI

struct TopicPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) { ForEach(Topic.allCases, content: row) }.padding(16)
            }
            .background(Color.ground.ignoresSafeArea())
            .navigationTitle("Choose a lesson")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(_ topic: Topic) -> some View {
        let isCurrent = model.isPractising && topic == model.session?.topic
        return Button {
            dismiss()
            if !isCurrent { model.startSet(topic) }
        } label: {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: topic.title).font(.title3.weight(.semibold))
                    Text(verbatim: topic.preview)
                        .font(.subheadline)
                        .foregroundStyle(isCurrent ? AnyShapeStyle(Color.ground.opacity(0.8)) : AnyShapeStyle(.secondary))
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                LetterView(text: topic.sample, ink: isCurrent ? .ground : .ink).frame(width: 84, height: 56)
                if isCurrent { Image(systemName: "checkmark").fontWeight(.semibold) }
            }
            .foregroundStyle(isCurrent ? Color.ground : .ink)
            .card(isCurrent ? .ink : .surface)
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isCurrent ? [.isButton, .isSelected] : .isButton)
    }
}

struct PlusTray: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if canBuild {
                    row("Write by hand", "hand.draw") {
                        dismiss()
                        model.updateDraft { $0.mode = .writing }
                    }
                    row("Build with marks", "character.cursor.ibeam") {
                        dismiss()
                        model.updateDraft { $0.mode = .building }
                    }
                }
                row("Listening practice", "headphones") { model.sheet = .listening }
                row("Record yourself", "mic") { model.sheet = .recorder }
                row("Letter chart", "tablecells") { model.sheet = .letterChart }
                row("Saved examples", "bookmark") { model.sheet = .savedPicker }
                row("Paste Arabic", "doc.on.clipboard") { model.sheet = .pasteWord }
                row("Import plain text", "doc.text") { model.sheet = .importText }
                if WordScanner.isSupported {
                    row("Scan a printed word", "text.viewfinder") { model.sheet = .scan }
                }
            }
            .groundedList()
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
