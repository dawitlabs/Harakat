import HarakatCore
import HarakatShared
import SwiftUI

/// Everything answered in one set, in order. Trying one again never changes its first score.
struct AnswersView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetStack {
            Group {
                if let session = model.session {
                    List {
                        ForEach(answered(session)) { step in
                            if let item = model.catalog[step.itemID] {
                                NavigationLink { ExampleView(itemID: item.id) } label: { row(step, item, session) }
                                    .swipeActions {
                                        Button("Try again", systemImage: "arrow.counterclockwise") { tryAgain(item.id) }
                                            .tint(.mark)
                                    }
                                    .contextMenu {
                                        Button("Try this one again", systemImage: "arrow.counterclockwise") { tryAgain(item.id) }
                                        Button("Copy with marks", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.arabic }
                                    }
                            }
                        }
                    }
                    .groundedList()
                }
            }
            .navigationTitle("Your answers")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func answered(_ session: PracticeSession) -> [Step] {
        session.steps.prefix(session.currentIndex + 1).filter { $0.tries > 0 || $0.result != .open }
    }

    private func row(_ step: Step, _ item: LessonItem, _ session: PracticeSession) -> some View {
        let entries = session.transcript.filter { $0.stepID == step.id }
        return HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: item.romanised).font(.title3.weight(.semibold))
                Text(verbatim: result(step)).font(.subheadline).foregroundStyle(.secondary)
                ForEach(entries) { entry in
                    if case .answer(let text, let isArabic) = entry.content {
                        HStack(spacing: 6) {
                            Text("You said").foregroundStyle(.secondary)
                            if isArabic { ArabicText(text, size: 24, maxWidth: 110) } else { Text(verbatim: text) }
                        }
                        .font(.subheadline)
                    } else if let correction = entry.correction {
                        Text(verbatim: correction.text).font(.subheadline)
                    }
                }
            }
            Spacer(minLength: 0)
            ArabicText(item.arabic, size: 44, maxWidth: 130, mark: .mark)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }

    private func result(_ step: Step) -> String {
        let suffix = switch step.kind {
        case .scored: ""
        case .recheck: ", second look"
        case .again: ", extra practice"
        }
        switch step.result {
        case .firstTry: return "Right away" + suffix
        case .corrected: return "After \(step.tries) tries" + suffix
        case .unfinished: return "Unfinished" + suffix
        case .open: return "Still open" + suffix
        }
    }

    private func tryAgain(_ itemID: String) {
        dismiss()
        model.practiseAgain(itemID)
    }
}
