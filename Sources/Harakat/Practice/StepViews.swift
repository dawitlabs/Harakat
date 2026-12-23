import HarakatCore
import SwiftUI

struct CurrentStepView: View {
    @Environment(AppModel.self) private var model
    let session: PracticeSession
    let step: Step
    let item: LessonItem
    let entries: [Entry]
    @AccessibilityFocusState.Binding var focus: PracticeThreadView.ThreadFocus?
    @State private var previewID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            hero
            ForEach(entries) { entry in
                EntryView(entry: entry, isAnswered: isAnswered)
            }
            if let guidance = model.guidance {
                Label { Text(verbatim: guidance) } icon: { Image(systemName: "info.circle") }
                    .font(.subheadline)
            }
            controls
        }
        .springs(on: session.phase)
        .onChange(of: session.phase) { _, _ in previewID = nil }
    }

    private var isAnswered: Bool { session.phase == .feedback || session.phase == .reveal }
    private var isBuilding: Bool { session.draft.mode == .building && !isAnswered }

    private var hero: some View {
        VStack(spacing: Space.related) {
            if step.kind != .scored {
                Text(step.kind == .recheck ? "Once more" : "Extra practice")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            if let shown = heroArabic {
                ArabicText(shown, size: item.isFragment ? 88 : 60, relativeTo: .largeTitle)
                    .frame(maxWidth: .infinity)
                    .contentTransition(.opacity)
                    .springs(on: shown)
                    .contextMenu { arabicMenu(shown) }
                    .accessibilityAction(named: "Compare", openLens)
            }
            HeroSound(item: item, isAnswered: isAnswered)
            Text(verbatim: promptText)
                .font(.title3)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .accessibilityFocused($focus, equals: .task)
        }
        .padding(.top, 12)
    }

    private var heroArabic: String? {
        if isAnswered { return item.arabic }
        if isBuilding { return session.draft.editor.isEmpty ? nil : session.draft.editor.text }
        if let previewID, let choice = item.choices.first(where: { $0.id == previewID }) { return choice.arabic }
        return item.displayedArabic
    }

    private var promptText: String {
        isBuilding && item.kind == .read ? "Build \(item.romanised) with marks." : item.prompt
    }

    @ViewBuilder
    private func arabicMenu(_ text: String) -> some View {
        Button("Copy with marks", systemImage: "doc.on.doc") { UIPasteboard.general.string = text }
        if isAnswered, item.contrast != nil {
            Button("Compare", systemImage: "arrow.left.arrow.right") { openLens() }
        }
    }

    private func openLens() {
        guard isAnswered, let contrast = item.contrast else { return }
        model.sheet = .lens(item.reading, contrast)
    }

    @ViewBuilder
    private var controls: some View {
        switch session.phase {
        case .prompt, .retry:
            VStack(spacing: Space.related) {
                if !isBuilding { ChoiceGrid(item: item, tried: triedChoices, previewID: $previewID) }
                if isBuilding, item.kind == .read {
                    Text("The choices are closed because this names the sound.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                HStack {
                    if model.preferences.showsHints, !step.hintShown {
                        Button("Hint", systemImage: "lightbulb") { model.showHint() }
                    }
                    Spacer()
                    Button("Skip") { model.skip() }
                }
                .font(.subheadline)
                .frame(minHeight: Space.hitTarget)
            }
        case .feedback, .reveal:
            AnsweredControls(item: item, continueTitle: continueTitle, focus: $focus)
        case .complete:
            EmptyView()
        }
    }

    private var triedChoices: Set<String> {
        let labels = entries.compactMap { entry -> String? in
            if case .answer(let text, _) = entry.content { text } else { nil }
        }
        return Set(item.choices.filter { labels.contains($0.label) }.map(\.id))
    }

    private var continueTitle: String {
        let next = session.steps.dropFirst(session.currentIndex + 1).first
        guard let next else { return "See how it went" }
        if next.kind == .recheck { return "Try an earlier one again" }
        return model.catalog[next.itemID]?.leadIn ?? "Next"
    }
}

struct HeroSound: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem
    let isAnswered: Bool

    var body: some View {
        if isAnswered {
            HStack(spacing: 20) {
                if model.canSpeak(item) {
                    Button("Hear the iPhone voice", systemImage: "speaker.wave.2") {
                        model.voice.speak(item.arabic, rate: model.preferences.speechRate)
                    }
                }
                if model.haptics.canPlay, item.kind != .concept {
                    Button("Feel the rhythm", systemImage: "hand.tap") {
                        Task { await model.haptics.play(model.rhythm(for: item.reading), label: item.romanised) }
                    }
                }
            }
            .font(.subheadline)
            .frame(minHeight: Space.hitTarget)
        }
    }
}

struct ChoiceGrid: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem
    let tried: Set<String>
    @Binding var previewID: String?

    var body: some View {
        VStack(spacing: Space.related) {
            ViewThatFits(in: .horizontal) {
                if item.choices.allSatisfy({ $0.label.count <= 12 }) {
                    HStack(spacing: Space.related) { buttons }
                }
                VStack(spacing: Space.related) { buttons }
            }
            if item.kind == .edit {
                Button("Check") {
                    if let previewID { model.submit(.choice(previewID)) }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(previewID == nil)
            }
        }
    }

    private var buttons: some View {
        ForEach(item.choices) { choice in
            Button { select(choice) } label: { label(choice) }
                .buttonStyle(QuietButtonStyle(isSelected: previewID == choice.id))
                .disabled(tried.contains(choice.id))
                .accessibilityLabel(Text(verbatim: spokenLabel(choice)))
                .accessibilityValue(tried.contains(choice.id) ? "Already tried" : "")
                .accessibilityAddTraits(previewID == choice.id ? .isSelected : [])
        }
    }

    private func select(_ choice: Choice) {
        guard item.kind == .edit else {
            model.submit(.choice(choice.id))
            return
        }
        previewID = previewID == choice.id ? nil : choice.id
        model.play(.markPlaced)
    }

    private func label(_ choice: Choice) -> some View {
        HStack(spacing: 6) {
            if tried.contains(choice.id) { Image(systemName: "xmark").font(.footnote) }
            if Arabic.containsArabic(choice.label), item.kind == .choose {
                ArabicText(choice.label, size: 34)
            } else {
                Text(verbatim: choice.label).font(.title3).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func spokenLabel(_ choice: Choice) -> String {
        Arabic.containsArabic(choice.label) ? SpokenForm.describe(choice.label) : choice.label
    }
}

struct AnsweredControls: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem
    let continueTitle: String
    @AccessibilityFocusState.Binding var focus: PracticeThreadView.ThreadFocus?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ItemActions(item: item)
            FollowUpRow(itemID: item.id)
            Button(continueTitle) { model.advance() }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityFocused($focus, equals: .next)
        }
    }
}

struct FollowUpRow: View {
    @Environment(AppModel.self) private var model
    let itemID: String

    var body: some View {
        FlowLayout {
            ForEach(model.engine.followUps(for: itemID)) { followUp in
                Button(followUp.rawValue) { model.answer(followUp, for: itemID) }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .frame(minHeight: Space.hitTarget)
            }
        }
    }
}

struct ItemActions: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem

    var body: some View {
        HStack(spacing: 4) {
            if let contrast = item.contrast {
                Button("Compare", systemImage: "arrow.left.arrow.right") {
                    model.sheet = .lens(item.reading, contrast)
                }
                .font(.subheadline)
                .frame(minHeight: Space.hitTarget)
                .padding(.trailing, 8)
            }
            IconButton(title: isSaved ? "Remove from saved" : "Save", symbol: isSaved ? "bookmark.fill" : "bookmark") {
                model.toggleSaved(item.id)
            }
            IconButton(title: "Copy with marks", symbol: "doc.on.doc") {
                UIPasteboard.general.string = item.arabic
            }
            ShareLink(item: item.shareText) { Image(systemName: "square.and.arrow.up") }
                .frame(minWidth: Space.hitTarget, minHeight: Space.hitTarget)
                .buttonStyle(.plain)
                .accessibilityLabel("Share")
            Menu("More for this example", systemImage: "ellipsis") {
                Button("Add to notebook", systemImage: "book.closed") {
                    model.sheet = .addToNotebook(itemID: item.id, sessionID: nil)
                }
                Button("Report a problem", systemImage: "flag") { model.sheet = .report(itemID: item.id) }
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: Space.hitTarget, minHeight: Space.hitTarget)
            .buttonStyle(.plain)
        }
    }

    private var isSaved: Bool { model.state.savedItems.contains(item.id) }
}

extension LessonItem {
    var shareText: String {
        [arabic, romanised, meaning].compactMap(\.self).joined(separator: "\n")
    }
}

struct PastStepView: View {
    @Environment(AppModel.self) private var model
    let step: Step
    let entries: [Entry]

    var body: some View {
        if let item = model.catalog[step.itemID] {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: item.prompt).font(.subheadline).foregroundStyle(.secondary)
                    ArabicText(item.arabic, size: 44)
                        .contextMenu {
                            Button("Copy with marks", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.arabic }
                            Button("Practise again", systemImage: "arrow.counterclockwise") { model.practiseAgain(item.id) }
                        }
                }
                ForEach(entries) { entry in EntryView(entry: entry, isAnswered: true) }
                Button("Try this one again", systemImage: "arrow.counterclockwise") { model.practiseAgain(item.id) }
                    .font(.subheadline)
                    .frame(minHeight: Space.hitTarget)
                    .accessibilityHint("Your first score stays the same")
                Divider()
            }
        }
    }
}

struct EntryView: View {
    @Environment(AppModel.self) private var model
    let entry: Entry
    let isAnswered: Bool

    var body: some View {
        switch entry.content {
        case .prompt:
            EmptyView()
        case .answer(let text, let isArabic):
            HStack {
                Spacer(minLength: 60)
                Group {
                    if isArabic { ArabicText(text, size: 26) } else { Text(verbatim: text) }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, isArabic ? 4 : 10)
                .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 20))
                .accessibilityElement(children: .combine)
                .accessibilityHint("Your answer")
            }
        case .praise(let itemID):
            praise(itemID)
        case .correction(let itemID, let correction):
            correctionBlock(itemID, correction)
        case .reveal(let itemID):
            if let item = model.catalog[itemID] {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Here it is").font(.headline)
                    ReadingLine(reading: item.reading)
                    Text(verbatim: item.why)
                }
            }
        case .note(let title, let body, let itemID):
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: title).font(.headline)
                if title != "Why?", let itemID, let item = model.catalog[itemID] {
                    Button { model.sheet = .example(itemID) } label: { ArabicText(item.arabic, size: 40) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens this example")
                }
                Text(verbatim: body).textSelection(.enabled)
            }
        case .skipped:
            Text("Skipped. It stays unfinished in this set.").foregroundStyle(.secondary)
        }
    }

    private func canCompare(_ item: LessonItem) -> Bool {
        isAnswered ? item.kind != .concept : item.kind == .read
    }

    @ViewBuilder
    private func praise(_ itemID: String) -> some View {
        if let item = model.catalog[itemID] {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.harakatAccent)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: "Yes. \(item.praise)").textSelection(.enabled)
                    if let meaning = item.meaning {
                        Text(verbatim: "\(item.romanised) means “\(meaning)”.").foregroundStyle(.secondary)
                    }
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private func correctionBlock(_ itemID: String, _ correction: Correction) -> some View {
        VStack(alignment: .leading, spacing: Space.related) {
            if let given = correction.given {
                HStack(alignment: .center, spacing: 10) {
                    ArabicText(given.arabic, size: 36)
                    Text(verbatim: "is \(given.romanised).").font(.title3)
                }
                .accessibilityElement(children: .combine)
            }
            Text(verbatim: correction.text).textSelection(.enabled)
            if let given = correction.given, let item = model.catalog[itemID], canCompare(item) {
                Button("Compare the two", systemImage: "arrow.left.arrow.right") {
                    model.sheet = .lens(item.reading, given, hidesFirstSound: !isAnswered)
                }
                .font(.subheadline)
                .frame(minHeight: Space.hitTarget)
            }
        }
    }
}

extension Entry {
    func spoken(in catalog: Catalog) -> String? {
        switch content {
        case .prompt, .answer: nil
        case .praise(let itemID): catalog[itemID].map { "Yes. \($0.praise)" }
        case .correction(_, let correction): "Not yet. \(correction.text)"
        case .reveal(let itemID): catalog[itemID].map { "Here it is. \($0.romanised). \($0.why)" }
        case .note(let title, let body, _): "\(title) \(body)"
        case .skipped: "Skipped."
        }
    }
}

struct CompletionView: View {
    @Environment(AppModel.self) private var model
    let session: PracticeSession

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Set finished").font(.title2.weight(.semibold))
            Text(verbatim: session.summary.sentence).font(.title3)
            if let itemID = session.troublesomeItem, let item = model.catalog[itemID] {
                Text(session.isPrivate ? "This one was hardest." : "This one comes back tomorrow.")
                    .foregroundStyle(.secondary)
                ReadingLine(reading: item.reading, showsRomanisation: model.preferences.showsRomanisation, size: 40)
                Button("Review one") { model.practiseAgain(itemID) }
                    .buttonStyle(QuietButtonStyle())
            }
            Button("Done") { model.leavePractice() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.top, 8)
    }
}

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
