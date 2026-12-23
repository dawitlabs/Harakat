import HarakatCore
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

    enum Focus: Hashable { case task, next }

    private static let space = "lesson"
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
                    LessonTopBar(session: session, close: close)
                    if session.isComplete {
                        LessonFinish(session: session, again: again, close: close)
                    } else if let item = model.currentItem {
                        lesson(item, session: session, isAnswered: Self.isAnswered(session))
                            .id(session.currentStep?.id)
                            .transition(.opacity)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
                .readableWidth()
            }
            .coordinateSpace(.named(Self.space))
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .toolbar(.hidden, for: .navigationBar)
            .onDisappear(perform: quiet)
        }
    }

    private var ground: some View {
        ZStack {
            Color.lessonGround
            if reduceMotion {
                Color.lessonMark.opacity(flood)
            } else {
                GeometryReader { geometry in
                    let origin = geometry.frame(in: .named(Self.space)).origin
                    let centre = markCentre
                    FloodShape(centre: CGPoint(x: centre.x - origin.x, y: centre.y - origin.y), progress: flood)
                        .fill(Color.lessonMark)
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
        VStack(spacing: 0) {
            headline(item, session: session, isAnswered: isAnswered)
            letter(item, isAnswered: isAnswered)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
            if isAnswered {
                answer(item, wasRevealed: session.phase == .reveal)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 40)))
            } else {
                LessonChoices(item: item, tried: tried, selected: isTrying ? attempt?.id : nil, choose: choose)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 40)))
            }
        }
    }

    private func headline(_ item: LessonItem, session: PracticeSession, isAnswered: Bool) -> some View {
        let correction = session.phase == .retry ? lastCorrection(session) : nil
        return Text(verbatim: correction ?? item.prompt)
            .font(correction == nil ? .title.weight(.semibold) : .title2.weight(.semibold))
            .foregroundStyle(Color.lessonInk)
            .contentTransition(.opacity)
            .frame(maxWidth: .infinity, minHeight: isAnswered ? 0 : 84, alignment: .topLeading)
            .frame(height: isAnswered ? 0 : nil)
            .opacity(isAnswered ? 0 : 1)
            .padding(.horizontal, 8)
            .accessibilityHidden(isAnswered)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($focus, equals: .task)
    }

    private func lastCorrection(_ session: PracticeSession) -> String? {
        guard let entry = session.transcript.last(where: { $0.stepID == session.currentStep?.id }),
              case .correction(_, let correction) = entry.content, !correction.text.isEmpty
        else { return nil }
        return correction.text
    }

    @ViewBuilder
    private func letter(_ item: LessonItem, isAnswered: Bool) -> some View {
        let shown = isAnswered ? item.arabic : item.displayedArabic
        if let shown {
            LetterView(
                text: shown, attempt: attempt?.arabic, isTrying: isTrying, neighbours: neighbours(of: item),
                ink: isAnswered ? .inkOnMark : .lessonInk, mark: isAnswered ? .white : .lessonMark,
                active: item.isFragment ? activeRole(item) : nil, isNudged: isNudged
            )
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("lesson")) } action: { letterFrame = $0 }
            .onTapGesture { touchLetter(item, isAnswered: isAnswered) }
        } else {
            Text(verbatim: item.romanised)
                .font(.system(size: 120, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.3)
                .foregroundStyle(Color.lessonInk)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("lesson")) } action: { letterFrame = $0 }
        }
    }

    private func activeRole(_ item: LessonItem) -> SoundSegment.Role? {
        guard !reduceMotion, let active = player.active else { return nil }
        return item.reading.segments.first { $0.id == active }?.role
    }

    private func answer(_ item: LessonItem, wasRevealed: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(verbatim: item.romanised)
                    .font(.system(size: 60, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                if let meaning = item.meaning {
                    Text(verbatim: meaning).font(.title3)
                }
            }
            Text(verbatim: wasRevealed ? item.why : item.praise)
                .font(.title3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 22)
            SoundStrip(
                segments: item.reading.segments, pattern: model.rhythm(for: item.reading),
                label: item.romanised, player: player
            )
            .padding(.bottom, 16)
            LessonPill(title: "Continue", action: next)
                .padding(.horizontal, -8)
                .accessibilityFocused($focus, equals: .next)
        }
        .foregroundStyle(Color.inkOnMark)
        .padding(.horizontal, 8)
    }

    private func choose(_ choice: Choice) {
        returning?.cancel()
        let step = model.session?.currentStep?.id
        if model.session?.draft.mode != .choices { model.updateDraft { $0.mode = .choices } }
        withAnimation(reduceMotion ? .default : .flood) { model.submit(.choice(choice.id)) }
        guard let session = model.session, session.currentStep?.id == step else { return }
        if Self.isAnswered(session) {
            land(session)
        } else if session.phase == .retry {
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
        guard let item = model.currentItem else { return }
        player.play(
            item.reading.segments, pattern: model.rhythm(for: item.reading), label: item.romanised, after: 0.75
        )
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
            player.play(item.reading.segments, pattern: model.rhythm(for: item.reading), label: item.romanised)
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
        withAnimation(reduceMotion ? .default : .drain) {
            model.advance()
            attempt = nil
            isTrying = false
            tried = []
            if model.session?.isComplete == false { flood = 0 }
        }
        focus = .task
    }

    private func again() {
        guard let topic = model.session?.topic else { return }
        withAnimation(reduceMotion ? .default : .drain) {
            model.startSet(topic)
            flood = 0
        }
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
