import HarakatCore
import HarakatShared
import SwiftUI

struct LetterLessonView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var focus: Focus?
    @State private var player: SoundPlayer
    @State private var flood: CGFloat
    @State private var letterFrame = CGRect.zero
    @State private var attempt: Choice?
    @State private var isTrying = false
    @State private var tried: Set<String> = []
    @State private var isNudged = false
    @State private var returning: Task<Void, Never>?
    @State private var aside: Aside?
    @Environment(\.dynamicTypeSize) private var typeSize

    enum Focus: Hashable { case task, next }

    private static let attemptSeconds = 1.3

    init(model: AppModel) {
        _player = State(initialValue: SoundPlayer(haptics: model.haptics))
        _flood = State(initialValue: model.session.map(Self.isAnswered) == true ? 1 : 0)
    }

    private static func isAnswered(_ session: PracticeSession) -> Bool {
        session.phase == .feedback || session.phase == .reveal || session.phase == .complete
    }

    var body: some View {
        if let session = model.session {
            ZStack {
                ground
                VStack(spacing: 0) {
                    LessonTopBar(session: session, item: model.currentItem, close: close)
                    if let caption = caption(session) {
                        Text(verbatim: caption)
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.bottom, 4)
                    }
                    if typeSize.isAccessibilitySize {
                        ScrollView { stage(session) }.scrollIndicators(.hidden)
                    } else {
                        stage(session)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .readableWidth()
            }
            .coordinateSpace(.named(LessonSpace.name))
            .toolbar(.hidden, for: .navigationBar)
            .onDisappear(perform: quiet)
            .onChange(of: session.currentStep?.id) { _, _ in stepChanged() }
            .onChange(of: session.isComplete) { _, _ in stepChanged() }
            .onChange(of: Self.isAnswered(session)) { _, isAnswered in
                guard isAnswered, flood < 1 else { return }
                withAnimation(reduceMotion ? .default : .flood) { flood = 1 }
            }
        }
    }

    @ViewBuilder
    private func stage(_ session: PracticeSession) -> some View {
        if session.isComplete {
            LessonFinish(session: session, again: again, repeatOne: { model.practiseAgain($0) }, close: close)
                .transition(.opacity)
        } else if let item = model.currentItem {
            lesson(item, session: session, isAnswered: Self.isAnswered(session))
                .id(session.currentStep?.id)
                .transition(.opacity)
        }
    }

    private func caption(_ session: PracticeSession) -> String? {
        if session.isComplete { return nil }
        let kind: String? = switch session.currentStep?.kind {
        case .recheck: "Once more"
        case .again: "Extra practice"
        default: nil
        }
        guard session.isPrivate else { return kind }
        return ["Private, nothing is saved", kind].compactMap(\.self).joined(separator: " · ")
    }

    /// Skipping, retrying and starting a new set can all happen from a menu or a sheet.
    private func stepChanged() {
        guard let session = model.session else { return }
        returning?.cancel()
        player.reset()
        let isFull = Self.isAnswered(session)
        withAnimation(reduceMotion ? .default : .drain) {
            attempt = nil
            isTrying = false
            tried = []
            aside = nil
            flood = isFull ? 1 : 0
        }
        focus = isFull ? .next : .task
    }

    private var ground: some View {
        ZStack {
            Color.ground
            if reduceMotion {
                Color.mark.opacity(flood)
            } else {
                GeometryReader { geometry in
                    let origin = geometry.frame(in: .named(LessonSpace.name)).origin
                    let centre = markCentre
                    FloodShape(centre: CGPoint(x: centre.x - origin.x, y: centre.y - origin.y), progress: flood)
                        .fill(Color.mark)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var markCentre: CGPoint {
        guard let item = model.currentItem, letterFrame.width > 0 else {
            return CGPoint(x: letterFrame.midX, y: letterFrame.midY)
        }
        let shown = item.displayedArabic ?? item.arabic
        let box = LetterView.box(for: shown, neighbours: neighbours(of: item))
        return LetterForms.form(shown).focus.applying(LetterFit.transform(from: box, to: letterFrame))
    }

    private func neighbours(of item: LessonItem) -> [String] {
        [item.arabic] + [item.base].compactMap(\.self) + item.choices.compactMap(\.arabic)
    }

    private func lesson(_ item: LessonItem, session: PracticeSession, isAnswered: Bool) -> some View {
        let shown = isAnswered ? asideItem ?? item : item
        let drawsOwnLetter = !isAnswered && session.draft.mode.makesMarks
        let rise: AnyTransition = reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 40))
        return VStack(spacing: 0) {
            headline(item, session: session, isAnswered: isAnswered)
            if !drawsOwnLetter {
                letter(shown, isAnswered: isAnswered)
                    .id(shown.id)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.9)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .frame(height: typeSize.isAccessibilitySize ? 260 : nil)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
            }
            if isAnswered {
                AnswerPanel(
                    item: item, shown: shown, aside: aside, wasRevealed: session.phase == .reveal,
                    player: player, follow: follow, next: next, focus: $focus
                )
                .transition(rise)
            } else {
                Group {
                    switch session.draft.mode {
                    case .choices:
                        LessonChoices(item: item, tried: tried, selected: isTrying ? attempt?.id : nil, choose: choose)
                    case .typing:
                        LessonTyping(item: item) { submit(.typed($0)) }
                    case .building:
                        LetterBuilder(letterFrame: $letterFrame) { submit(.built(session.draft.editor.text)) }
                    case .writing:
                        LetterWriter(letterFrame: $letterFrame, item: item) { submit(.built(session.draft.editor.text)) }
                    }
                }
                .transition(rise)
                LessonWays(session: session, item: item, change: change)
                    .transition(rise)
            }
        }
    }

    private var asideItem: LessonItem? {
        guard case .example(let id) = aside else { return nil }
        return model.catalog[id]
    }

    private func change(to mode: Draft.Mode) {
        returning?.cancel()
        withAnimation(reduceMotion ? .default : .change) {
            isTrying = false
            model.updateDraft { $0.mode = mode }
        }
        focus = .task
    }

    private func follow(_ next: Aside?) {
        withAnimation(reduceMotion ? .default : .travel) { aside = next }
        guard let shown = asideItem ?? model.currentItem else { return }
        let words = next == .why ? shown.why : "\(shown.romanised). \(shown.praise)"
        AccessibilityNotification.Announcement(words).post()
        if next != .why { sound(shown, after: 0.4) }
    }

    private func headline(_ item: LessonItem, session: PracticeSession, isAnswered: Bool) -> some View {
        let message = isAnswered ? nil : message(session)
        return Text(verbatim: message ?? prompt(item, session))
            .font(message == nil ? .title.weight(.semibold) : .title2.weight(.semibold))
            .foregroundStyle(Color.ink)
            .contentTransition(.opacity)
            .animation(reduceMotion ? nil : .change, value: message)
            .frame(maxWidth: .infinity, minHeight: isAnswered ? 0 : 84, alignment: .topLeading)
            .frame(height: isAnswered ? 0 : nil)
            .opacity(isAnswered ? 0 : 1)
            .padding(.horizontal, 8)
            .accessibilityHidden(isAnswered)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($focus, equals: .task)
    }

    private func prompt(_ item: LessonItem, _ session: PracticeSession) -> String {
        guard item.kind == .read else { return item.prompt }
        return switch session.draft.mode {
        case .building: "Build \(item.romanised) with marks."
        case .writing: "Write \(item.romanised) by hand."
        case .choices, .typing: item.prompt
        }
    }

    private func message(_ session: PracticeSession) -> String? {
        if let guidance = model.guidance { return guidance }
        let entry = session.transcript.last { $0.stepID == session.currentStep?.id }
        switch entry?.content {
        case .correction(_, let correction) where !correction.text.isEmpty: return correction.text
        case .note("Hint", let body, _): return body
        default: return nil
        }
    }

    @ViewBuilder
    private func letter(_ item: LessonItem, isAnswered: Bool) -> some View {
        let shown = isAnswered ? item.arabic : item.displayedArabic
        if let shown {
            LetterView(
                text: shown, attempt: attempt?.arabic, isTrying: isTrying, neighbours: neighbours(of: item),
                ink: isAnswered ? .inkOnMark : .ink, mark: isAnswered ? .white : .mark,
                active: item.isFragment ? activeRole(item) : nil, isNudged: isNudged
            )
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(LessonSpace.name)) } action: { letterFrame = $0 }
            .onTapGesture { touchLetter(item, isAnswered: isAnswered) }
        } else {
            Text(verbatim: item.romanised)
                .font(.system(size: 120, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .foregroundStyle(Color.ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(LessonSpace.name)) } action: { letterFrame = $0 }
        }
    }

    private func activeRole(_ item: LessonItem) -> SoundSegment.Role? {
        guard !reduceMotion, let active = player.active else { return nil }
        return item.reading.segments.first { $0.id == active }?.role
    }

    private func choose(_ choice: Choice) {
        submit(.choice(choice.id), choice: choice)
    }

    private func submit(_ submission: Submission, choice: Choice? = nil) {
        returning?.cancel()
        let step = model.session?.currentStep?.id
        withAnimation(reduceMotion ? .default : .flood) { model.submit(submission) }
        guard let session = model.session, session.currentStep?.id == step, model.guidance == nil else { return }
        if Self.isAnswered(session) {
            land(session)
        } else if session.phase == .retry, let choice {
            slide(choice)
        }
        announce(session)
    }

    private func land(_ session: PracticeSession) {
        withAnimation(reduceMotion ? .default : .flood) {
            isTrying = false
            flood = 1
        }
        focus = .next
        if let item = model.currentItem { sound(item, after: 0.75) }
    }

    private func sound(_ item: LessonItem, after delay: Double = 0) {
        player.play(item.reading.segments, pattern: model.rhythm(for: item.reading), label: item.romanised, after: delay)
    }

    private func slide(_ choice: Choice) {
        tried.insert(choice.id)
        attempt = choice
        withAnimation(reduceMotion ? .default : .travel) { isTrying = true }
        returning = Task {
            try? await Task.sleep(for: .seconds(Self.attemptSeconds))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? .default : .travel) { isTrying = false }
            focus = .task
        }
    }

    private func touchLetter(_ item: LessonItem, isAnswered: Bool) {
        if isAnswered {
            sound(item)
            return
        }
        guard !isTrying, !isNudged else { return }
        model.play(.markPlaced)
        guard !reduceMotion else { return }
        withAnimation(.press) { isNudged = true } completion: {
            withAnimation(.travel) { isNudged = false }
        }
    }

    private func next() {
        quiet()
        withAnimation(reduceMotion ? .default : .drain) { model.advance() }
    }

    private func again() {
        guard let topic = model.session?.topic else { return }
        withAnimation(reduceMotion ? .default : .drain) { model.startSet(topic) }
    }

    private func close() {
        quiet()
        model.leavePractice()
    }

    private func quiet() {
        returning?.cancel()
        player.reset()
    }

    private func announce(_ session: PracticeSession) {
        guard let words = session.transcript.last?.spoken(in: model.catalog) else { return }
        var announcement = AttributedString(words)
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }
}
