import HarakatCore
import SwiftUI

struct SessionActions: View {
    @Environment(AppModel.self) private var model
    let session: PracticeSession

    var body: some View {
        Button("Rename", systemImage: "pencil") { model.renaming = session.id }
        Button(session.isPinned ? "Unpin" : "Pin", systemImage: session.isPinned ? "pin.slash" : "pin") {
            model.updateState { $0.update(session.id) { $0.isPinned.toggle() } }
        }
        Button("Add to notebook", systemImage: "book.closed") {
            model.sheet = .addToNotebook(itemID: nil, sessionID: session.id)
        }
        ShareLink(item: shareText) { Label("Share", systemImage: "square.and.arrow.up") }
        Button(session.isArchived ? "Move out of archive" : "Archive", systemImage: "archivebox") {
            model.updateState { $0.update(session.id) { $0.isArchived.toggle() } }
        }
        Button("Delete", systemImage: "trash", role: .destructive) { model.deleting = session.id }
    }

    private var shareText: String {
        let examples = session.scoredSteps.compactMap { model.catalog[$0.itemID] }
            .map { "\($0.arabic)  \($0.romanised)" }
        return ([session.title, session.summary.sentence] + examples).joined(separator: "\n")
    }
}

extension LessonItem {
    var shareText: String {
        [arabic, romanised, meaning].compactMap(\.self).joined(separator: "\n")
    }
}
