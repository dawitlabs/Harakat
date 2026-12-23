import HarakatCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @AccessibilityFocusState private var isHistoryFocused: Bool

    var body: some View {
        List {
            if let session = model.resumable {
                Section {
                    action("Resume \(session.title)", detail: "You’re on \(session.progressLabel)", symbol: "play") {
                        model.resume(session.id)
                    }
                }
            }
            Section("Due today") {
                if model.dueCount > 0 {
                    action(
                        "Review \(min(model.dueCount, SetPlanner.setSize))", detail: dueDetail, symbol: "arrow.counterclockwise"
                    ) { model.startReview() }
                } else {
                    Text(verbatim: emptyReview).foregroundStyle(.secondary)
                }
            }
            Section("Next") {
                let topic = model.planner.suggestedTopic(review: model.state.review)
                action(topic.title, detail: topic.preview, symbol: "book", sample: topic.sample) { model.startSet(topic) }
                action("Choose a lesson", detail: "Seven short topics", symbol: "list.bullet") { model.sheet = .topics }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Home")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("History", systemImage: "line.2.horizontal") { model.isSidebarOpen = true }
                    .accessibilityFocused($isHistoryFocused)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("New set", systemImage: "square.and.pencil") {
                    model.startSet(model.planner.suggestedTopic(review: model.state.review))
                }
            }
        }
        .onChange(of: model.isSidebarOpen) { _, isOpen in
            if !isOpen { isHistoryFocused = true }
        }
    }

    private var dueDetail: String {
        model.dueCount > SetPlanner.setSize ? "\(model.dueCount) are waiting. This does five." : "Takes a minute or two"
    }

    private var emptyReview: String { model.state.review.emptyMessage(today: model.today) }

    private func action(
        _ title: String, detail: String, symbol: String, sample: String? = nil, perform: @escaping () -> Void
    ) -> some View {
        Button(action: perform) {
            HStack(spacing: 14) {
                Image(systemName: symbol).foregroundStyle(Color.harakatAccent).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title).font(.body.weight(.medium))
                    Text(verbatim: detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if let sample { ArabicText(sample, size: 26) }
            }
            .frame(minHeight: Space.choiceHeight)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

extension ReviewBook {
    func emptyMessage(today: LocalDay) -> String {
        guard let nextDue else { return "Nothing yet. Answers you miss come back here the next day." }
        if nextDue == today.adding(days: 1) { return "Nothing today. The next ones are due tomorrow." }
        return "Nothing today. The next ones are due on \(nextDue.formatted)."
    }
}

extension LocalDay {
    var formatted: String {
        let parts = DateComponents(calendar: Calendar(identifier: .gregorian), year: year, month: month, day: day)
        guard let date = parts.date else { return "\(day)/\(month)" }
        return date.formatted(.dateTime.day().month(.wide).locale(Locale(identifier: "en")))
    }
}
