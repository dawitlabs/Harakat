import HarakatCore
import HarakatShared
import SwiftUI

struct LessonTopBar: View {
    @Environment(AppModel.self) private var model
    let session: PracticeSession
    let item: LessonItem?
    let close: () -> Void

    private var isOnFlood: Bool { session.phase != .prompt && session.phase != .retry }

    var body: some View {
        HStack(spacing: 4) {
            Button("Close lesson", systemImage: "xmark", action: close)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .frame(width: Space.hitTarget, height: Space.hitTarget)
            HStack(spacing: 6) {
                ForEach(Array(session.steps.enumerated()), id: \.element.id) { index, _ in
                    Capsule().opacity(index <= session.currentIndex ? 1 : 0.16).frame(height: 4)
                }
            }
            .padding(.horizontal, 6)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: "Question \(session.currentIndex + 1) of \(session.steps.count)"))
            if isOnFlood, !session.isComplete, let item {
                Button(isSaved(item) ? "Remove from saved" : "Save", systemImage: isSaved(item) ? "bookmark.fill" : "bookmark") {
                    model.toggleSaved(item.id)
                }
                .labelStyle(.iconOnly)
                .font(.title3.weight(.medium))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: Space.hitTarget, height: Space.hitTarget)
            }
            LessonMenu(session: session, item: isOnFlood ? item : nil)
        }
        .foregroundStyle(isOnFlood ? Color.inkOnMark : .ink)
        .tint(isOnFlood ? .inkOnMark : .ink)
        .buttonStyle(PressStyle())
        .accessibilityShowsLargeContentViewer()
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .padding(.bottom, 10)
    }

    private func isSaved(_ item: LessonItem) -> Bool { model.state.savedItems.contains(item.id) }
}

struct LessonMenu: View {
    @Environment(AppModel.self) private var model
    let session: PracticeSession
    let item: LessonItem?

    var body: some View {
        Menu {
            if let item, !session.isComplete {
                Section {
                    Button("Copy with marks", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.arabic }
                    ShareLink(item: item.shareText)
                    Button("Add to notebook", systemImage: "book.closed") {
                        model.sheet = .addToNotebook(itemID: item.id, sessionID: nil)
                    }
                    Button("Report a problem", systemImage: "flag") { model.sheet = .report(itemID: item.id) }
                }
            }
            Section {
                Button("Choose a lesson", systemImage: "book") { model.sheet = .topics }
                Button("New set", systemImage: "square.and.pencil") { model.startSet(session.topic) }
                Button("Private practice", systemImage: "eye.slash") { model.startSet(session.topic, isPrivate: true) }
                Button("Tools", systemImage: "plus.circle") { model.sheet = .plus }
            }
            if session.hasAnswers {
                Button("Your answers", systemImage: "list.bullet") { model.sheet = .answers }
            }
            if !session.isPrivate {
                Menu("This set", systemImage: "folder") { SessionActions(session: session) }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.title3.weight(.semibold))
                .frame(width: Space.hitTarget, height: Space.hitTarget)
                .contentShape(.rect)
        }
        .accessibilityLabel("Lesson menu")
    }
}

struct LessonChoices: View {
    let item: LessonItem
    let tried: Set<String>
    let selected: String?
    let choose: (Choice) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    private static let shortLabel = 5

    private var showsLetters: Bool { item.kind == .choose || item.kind == .edit }
    private var isStacked: Bool {
        if typeSize.isAccessibilitySize { return true }
        let longest = item.choices.map(\.label.count).max() ?? 0
        return !showsLetters && longest > Self.shortLabel
    }

    var body: some View {
        let layout = isStacked ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            ForEach(item.choices) { choice in
                Button { choose(choice) } label: { label(choice) }
                    .buttonStyle(PressStyle())
                    .disabled(tried.contains(choice.id))
                    .opacity(tried.contains(choice.id) && selected != choice.id ? 0.35 : 1)
                    .accessibilityLabel(Text(verbatim: spoken(choice)))
                    .accessibilityValue(tried.contains(choice.id) ? "Already tried" : "")
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func label(_ choice: Choice) -> some View {
        let isSelected = selected == choice.id
        let ink = isSelected ? Color.ground : Color.ink
        return VStack(spacing: 6) {
            if showsLetters, let arabic = choice.arabic {
                LetterView(text: arabic, neighbours: item.choices.compactMap(\.arabic), ink: ink)
                    .frame(height: 76)
                    .padding(.horizontal, 10)
                if item.kind == .edit {
                    Text(verbatim: choice.label)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
            } else {
                Text(verbatim: choice.label)
                    .display(isStacked ? 24 : 36)
                    .minimumScaleFactor(0.5)
                    .lineLimit(isStacked ? 3 : 1)
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: isStacked ? 64 : 112)
        .background(isSelected ? Color.ink : Color.surface, in: .rect(cornerRadius: isStacked ? 28 : 32, style: .continuous))
    }

    private func spoken(_ choice: Choice) -> String {
        guard showsLetters, let arabic = choice.arabic else { return choice.label }
        let described = SpokenForm.describe(arabic)
        return item.kind == .edit ? "\(choice.label), \(described)" : described
    }
}

/// The other ways to answer, always in reach under the choices.
struct LessonWays: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: PracticeSession
    let item: LessonItem
    let change: (Draft.Mode) -> Void

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(FlowLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 0))
        layout {
            if session.draft.mode != .choices, !model.engine.isBuildOnly(session) {
                way("Choices") { change(.choices) }
            }
            if session.draft.mode != .writing, item.acceptsBuiltAnswer { way("Write it") { change(.writing) } }
            if session.draft.mode != .building, item.acceptsBuiltAnswer { way("Build it") { change(.building) } }
            if session.draft.mode == .choices, item.kind != .concept { way("Type it") { change(.typing) } }
            if let given {
                way("Compare") { model.sheet = .lens(item.reading, given, hidesFirstSound: true) }
            } else if model.preferences.showsHints, session.currentStep?.hintShown == false {
                way("Hint") { model.showHint() }
            }
            way("Skip") { withAnimation(reduceMotion ? .default : .drain) { model.skip() } }
        }
        .frame(maxWidth: .infinity)
    }

    private var given: Reading? {
        guard session.phase == .retry, item.kind == .read,
              let entry = session.transcript.last(where: { $0.stepID == session.currentStep?.id && $0.correction != nil })
        else { return nil }
        return entry.correction?.given
    }

    private func way(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.callout.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(Color.ink)
            .frame(maxWidth: typeSize.isAccessibilitySize ? nil : .infinity, minHeight: 48)
            .contentShape(.rect)
            .buttonStyle(PressStyle())
    }
}

struct LessonTyping: View {
    @Environment(AppModel.self) private var model
    @FocusState private var isFocused: Bool
    let item: LessonItem
    let send: (String) -> Void

    var body: some View {
        let text = model.session?.draft.typed ?? ""
        HStack(alignment: .bottom, spacing: 8) {
            TextField(item.acceptsTypedReading ? "Type the sound" : "Type it in Arabic", text: typed, axis: .vertical)
                .font(.title2.weight(.semibold))
                .lineLimit(1...3)
                .focused($isFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.send)
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(minHeight: 64)
                .background(Color.surface, in: .rect(cornerRadius: Space.corner, style: .continuous))
            Button("Send answer", systemImage: "arrow.up") { submit(text) }
                .labelStyle(.iconOnly)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color.ground)
                .frame(width: 64, height: 64)
                .background(Color.ink, in: .circle)
                .buttonStyle(PressStyle())
                .opacity(text.isEmpty ? 0.3 : 1)
                .disabled(text.isEmpty)
        }
        .task { isFocused = true }
    }

    private var typed: Binding<String> {
        Binding { model.session?.draft.typed ?? "" } set: { text in
            let current = model.session?.draft.typed ?? ""
            if !current.isEmpty, text == current + "\n" { return submit(current) }
            model.updateDraft { $0.typed = text }
        }
    }

    private func submit(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        send(trimmed)
    }
}

struct LessonFinish: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false
    let session: PracticeSession
    let again: () -> Void
    let repeatOne: (String) -> Void
    let close: () -> Void

    private var readings: [LessonItem] {
        var seen: Set<String> = []
        return session.scoredSteps.compactMap { model.catalog[$0.itemID] }.filter { seen.insert($0.arabic).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            FlowLayout(spacing: 20) {
                ForEach(Array(readings.enumerated()), id: \.element.id) { index, item in
                    Button { model.sheet = .example(item.id) } label: {
                        LetterView(text: item.arabic, ink: .inkOnMark, mark: .white)
                            .frame(width: item.isFragment ? 92 : 170, height: 96)
                    }
                    .buttonStyle(PressStyle())
                    .offset(y: hasLanded || reduceMotion ? 0 : 90)
                    .opacity(hasLanded ? 1 : 0)
                    .animation(reduceMotion ? .default : .travel.delay(0.2 + Double(index) * 0.09), value: hasLanded)
                    .accessibilityHint("Opens this example")
                }
            }
            Spacer(minLength: 0)
            Text(verbatim: "\(session.summary.firstTry) of \(session.scoredSteps.count)").display(76).minimumScaleFactor(0.6)
            Text("right away").font(.title2)
            Text(verbatim: detail).font(.body).padding(.top, 8).padding(.bottom, 24)
            VStack(spacing: 8) {
                Pill(title: "Next set", isOnMark: true, action: again)
                HStack(spacing: 8) {
                    if let hardest { Pill(title: "Try \(hardest.romanised)", isFilled: false, isOnMark: true) { repeatOne(hardest.id) } }
                    Pill(title: "Done", isFilled: false, isOnMark: true, action: close)
                }
            }
            .padding(.horizontal, -8)
        }
        .foregroundStyle(Color.inkOnMark)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onAppear { hasLanded = true }
    }

    private var hardest: LessonItem? { session.troublesomeItem.flatMap { model.catalog[$0] } }

    private var detail: String {
        if session.isPrivate { return "This set was private, so nothing here is saved." }
        guard let hardest else { return "You got every one on the first try." }
        return "\(hardest.romanised) was the hardest. It comes back tomorrow."
    }
}

extension Entry {
    var correction: Correction? {
        if case .correction(_, let correction) = content { correction } else { nil }
    }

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
