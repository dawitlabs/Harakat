import Foundation

public struct SessionEngine: Sendable {
    public enum Outcome: Equatable, Sendable {
        case recorded(Attempt)
        case guidance(String)
        case ignored
    }

    public static let triesBeforeReveal = 3
    public static let recheckGap = 2

    public let catalog: Catalog
    private let makeID: @Sendable () -> UUID

    public init(catalog: Catalog, makeID: @escaping @Sendable () -> UUID = { UUID() }) {
        self.catalog = catalog
        self.makeID = makeID
    }

    public func start(
        topic: Topic, itemIDs: [String], title: String? = nil, isPrivate: Bool = false, at date: Date
    ) -> PracticeSession {
        let steps = itemIDs.filter { catalog[$0] != nil }.map { makeStep($0, kind: .scored) }
        var session = PracticeSession(
            id: makeID(), title: title ?? topic.title, topic: topic, isPrivate: isPrivate,
            createdAt: date, updatedAt: date, steps: steps
        )
        openCurrentStep(in: &session)
        return session
    }

    public func submit(
        _ submission: Submission, id: UUID, to session: inout PracticeSession, at date: Date
    ) -> Outcome {
        guard session.phase == .prompt || session.phase == .retry,
              !session.submissionIDs.contains(id),
              let step = session.currentStep,
              let item = catalog[step.itemID]
        else { return .ignored }
        if isBuildOnly(session), case .choice = submission { return .ignored }
        if isBuildOnly(session), case .typed = submission { return .ignored }

        let verdict = Grader.grade(submission, for: item)
        if case .needsGuidance(let message) = verdict { return .guidance(message) }

        session.submissionIDs.insert(id)
        session.updatedAt = date
        let isFirstTry = step.tries == 0
        session.steps[session.currentIndex].tries += 1
        append(answerContent(for: submission, item: item), to: &session)

        if case .incorrect(let correction) = verdict {
            recordMiss(correction, item: item, isFirstTry: isFirstTry, in: &session)
        } else {
            session.steps[session.currentIndex].result = isFirstTry ? .firstTry : .corrected
            session.phase = .feedback
            append(.praise(itemID: item.id), to: &session)
        }
        session.draft = Draft(mode: session.draft.mode, editor: editorAfter(submission, item: item, in: session))

        return .recorded(Attempt(
            id: id, sessionID: session.id, stepID: step.id, itemID: item.id, date: date,
            submission: submission, isCorrect: verdict == .correct,
            isFirstTry: isFirstTry, isScored: step.kind == .scored
        ))
    }

    /// Building a reading question names its sound, so the choices stay closed until it is answered.
    public func isBuildOnly(_ session: PracticeSession) -> Bool {
        guard session.draft.mode == .building, let step = session.currentStep else { return false }
        return catalog[step.itemID]?.kind == .read
    }

    public func advance(_ session: inout PracticeSession, at date: Date) {
        guard session.phase == .feedback || session.phase == .reveal else { return }
        moveOn(&session, at: date)
    }

    public func skip(_ session: inout PracticeSession, at date: Date) {
        guard session.phase == .prompt || session.phase == .retry, let step = session.currentStep else { return }
        session.steps[session.currentIndex].result = .unfinished
        append(.skipped(itemID: step.itemID), to: &session)
        moveOn(&session, at: date)
    }

    public func showHint(in session: inout PracticeSession) {
        guard let step = session.currentStep, !step.hintShown, let item = catalog[step.itemID],
              session.phase == .prompt || session.phase == .retry
        else { return }
        session.steps[session.currentIndex].hintShown = true
        append(.note(title: "Hint", body: hint(for: item), itemID: nil), to: &session)
    }

    public enum FollowUp: String, CaseIterable, Identifiable, Sendable {
        case why = "Why?"
        case another = "Another example"
        case opposite = "Try the opposite"
        public var id: String { rawValue }
    }

    public func followUps(for itemID: String) -> [FollowUp] {
        guard let item = catalog[itemID] else { return [] }
        return FollowUp.allCases.filter { followUp in
            switch followUp {
            case .why: !item.why.isEmpty
            case .another: item.another.flatMap { catalog[$0] } != nil
            case .opposite: item.opposite.flatMap { catalog[$0] } != nil
            }
        }
    }

    public func answer(_ followUp: FollowUp, for itemID: String, in session: inout PracticeSession) {
        guard let item = catalog[itemID] else { return }
        switch followUp {
        case .why:
            append(.note(title: followUp.rawValue, body: item.why, itemID: item.id), to: &session)
        case .another:
            appendExample(item.another, title: followUp.rawValue, to: &session)
        case .opposite:
            appendExample(item.opposite, title: followUp.rawValue, to: &session)
        }
    }

    public func practiseAgain(itemID: String, in session: inout PracticeSession, at date: Date) {
        guard catalog[itemID] != nil else { return }
        let step = makeStep(itemID, kind: .again)
        if session.phase == .complete {
            session.steps.append(step)
            session.currentIndex = session.steps.count - 1
        } else if session.phase == .feedback || session.phase == .reveal {
            session.currentIndex += 1
            session.steps.insert(step, at: session.currentIndex)
        } else {
            session.steps.insert(step, at: session.currentIndex)
        }
        session.updatedAt = date
        openCurrentStep(in: &session)
    }

    private func recordMiss(
        _ correction: Correction, item: LessonItem, isFirstTry: Bool, in session: inout PracticeSession
    ) {
        append(.correction(itemID: item.id, correction), to: &session)
        if isFirstTry, session.steps[session.currentIndex].kind == .scored {
            queueRecheck(of: item.id, in: &session)
        }
        if session.steps[session.currentIndex].tries >= Self.triesBeforeReveal {
            session.steps[session.currentIndex].result = .unfinished
            session.phase = .reveal
            append(.reveal(itemID: item.id), to: &session)
        } else {
            session.phase = .retry
        }
    }

    /// A missed build stays on screen, because its correction points at the marks that were placed.
    private func editorAfter(_ submission: Submission, item: LessonItem, in session: PracticeSession) -> MarkEditor {
        if case .built = submission, session.phase == .retry { return session.draft.editor }
        return MarkEditor(text: item.buildStart)
    }

    private func queueRecheck(of itemID: String, in session: inout PracticeSession) {
        let position = session.currentIndex + Self.recheckGap + 1
        guard position <= session.steps.count else { return }
        session.steps.insert(makeStep(itemID, kind: .recheck), at: position)
    }

    private func moveOn(_ session: inout PracticeSession, at date: Date) {
        session.updatedAt = date
        if session.currentIndex + 1 < session.steps.count {
            session.currentIndex += 1
            openCurrentStep(in: &session)
        } else {
            session.phase = .complete
            session.draft = Draft()
        }
    }

    private func openCurrentStep(in session: inout PracticeSession) {
        guard let step = session.currentStep, let item = catalog[step.itemID] else {
            session.phase = .complete
            return
        }
        session.phase = .prompt
        session.draft = Draft(editor: MarkEditor(text: item.buildStart))
        append(.prompt(itemID: item.id, kind: step.kind), to: &session)
    }

    private func appendExample(_ id: String?, title: String, to session: inout PracticeSession) {
        guard let id, let example = catalog[id] else { return }
        let meaning = example.meaning.map { " It means “\($0)”." } ?? ""
        append(
            .note(title: title, body: "This is \(example.romanised).\(meaning) \(example.praise)", itemID: id),
            to: &session
        )
    }

    private func hint(for item: LessonItem) -> String {
        if let mark = Arabic.clusters(in: item.arabic).lazy.compactMap({ cluster in
            Mark.allCases.reversed().first { cluster.has($0) }
        }).first {
            return "Find the \(mark.name) first. It means \(mark.effect)."
        }
        return "Look at each letter in turn, right to left."
    }

    private func answerContent(for submission: Submission, item: LessonItem) -> Entry.Content {
        switch submission {
        case .choice(let id):
            let label = item.choices.first { $0.id == id }?.label ?? id
            return .answer(text: label, isArabic: Arabic.containsArabic(label))
        case .typed(let text), .built(let text):
            return .answer(text: text, isArabic: Arabic.containsArabic(text))
        }
    }

    private func makeStep(_ itemID: String, kind: Step.Kind) -> Step {
        Step(id: makeID(), itemID: itemID, kind: kind, result: .open, tries: 0, hintShown: false)
    }

    private func append(_ content: Entry.Content, to session: inout PracticeSession) {
        guard let step = session.currentStep else { return }
        let entry = Entry(id: makeID(), stepID: step.id, content: content)
        session.transcript.append(entry)
        session.lastVisibleEntry = entry.id
    }
}
