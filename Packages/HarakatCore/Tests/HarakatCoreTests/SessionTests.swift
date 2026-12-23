import Foundation
import Testing
@testable import HarakatCore

@Suite struct SessionTests {
    let engine: SessionEngine
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let today = LocalDay(year: 2027, month: 1, day: 15)

    init() throws { engine = SessionEngine(catalog: try Catalog.bundled()) }

    func firstSet(isPrivate: Bool = false) -> PracticeSession {
        engine.start(topic: .shortVowels, itemIDs: Catalog.firstSet, isPrivate: isPrivate, at: now)
    }

    @discardableResult
    func answer(_ choice: String, in session: inout PracticeSession, id: UUID = UUID()) -> SessionEngine.Outcome {
        engine.submit(.choice(choice), id: id, to: &session, at: now)
    }

    func answerCorrectly(_ session: inout PracticeSession) throws {
        let step = try #require(session.currentStep)
        let choice = try #require(engine.catalog[step.itemID]?.correctChoice)
        guard case .recorded = answer(choice.id, in: &session) else { throw Stuck() }
        engine.advance(&session, at: now)
    }

    struct Stuck: Error {}

    @Test func aCorrectedItemCountsOnceAndComesBackOnce() throws {
        var session = firstSet()
        answer("si", in: &session)
        #expect(session.phase == .retry)
        answer("sa", in: &session)
        #expect(session.phase == .feedback)
        engine.advance(&session, at: now)
        #expect(session.steps.map(\.kind) == [.scored, .scored, .scored, .recheck, .scored, .scored])
        #expect(session.steps[3].itemID == "short.s.a")
        while !session.isComplete { try answerCorrectly(&session) }
        #expect(session.summary == PracticeSummary(firstTry: 4, corrected: 1, unfinished: 0))
        #expect(session.summary.sentence == "4 right away · 1 after practice")
        #expect(session.troublesomeItem == "short.s.a")
        #expect(session.transcript.contains { if case .correction = $0.content { true } else { false } })
    }

    @Test func progressCountsOnlyTheFiveItems() throws {
        var session = firstSet()
        var labels = [session.progressLabel]
        answer("si", in: &session)
        while !session.isComplete {
            try answerCorrectly(&session)
            labels.append(session.progressLabel)
        }
        #expect(labels.first == "1 of 5" && labels.last == "5 of 5")
        #expect(!labels.contains("6 of 5"))
    }

    @Test func aRepeatedSubmissionIsIgnored() {
        var session = firstSet()
        let id = UUID()
        answer("si", in: &session, id: id)
        let before = session
        #expect(answer("sa", in: &session, id: id) == .ignored)
        #expect(session == before)
        answer("sa", in: &session)
        #expect(answer("sa", in: &session) == .ignored)
    }

    @Test func guidanceLeavesTheDraftAndTheScoreAlone() {
        var session = firstSet()
        session.draft = Draft(mode: .typing, typed: "sa!")
        let before = session
        guard case .guidance = engine.submit(.typed("sa!"), id: UUID(), to: &session, at: now) else {
            Issue.record("unsupported input was graded")
            return
        }
        #expect(session == before)
    }

    @Test(arguments: [Draft.Mode.building, .writing])
    func makingAReadingQuestionClosesTheChoices(mode: Draft.Mode) {
        var session = firstSet()
        session.draft.mode = mode
        #expect(engine.isBuildOnly(session))
        #expect(answer("sa", in: &session) == .ignored)
        #expect(engine.submit(.typed("sa"), id: UUID(), to: &session, at: now) == .ignored)
        guard case .recorded(let attempt) = engine.submit(.built("سَ"), id: UUID(), to: &session, at: now) else {
            Issue.record("a built answer was refused")
            return
        }
        #expect(attempt.isCorrect && session.phase == .feedback)
        engine.advance(&session, at: now)
        #expect(!engine.isBuildOnly(session))
    }

    @Test func aMissedBuildStaysOnScreenUntilTheAnswerIsShown() {
        var session = firstSet()
        session.draft.mode = .building
        for tries in 1...SessionEngine.triesBeforeReveal {
            session.draft.editor.place(.kasrah, on: 0)
            engine.submit(.built(session.draft.editor.text), id: UUID(), to: &session, at: now)
            let isShown = tries == SessionEngine.triesBeforeReveal
            #expect(session.phase == (isShown ? .reveal : .retry))
            #expect(Arabic.matches(session.draft.editor.text, isShown ? "س" : "سِ"))
        }
    }

    @Test func threeMissesRevealTheAnswer() {
        var session = firstSet()
        for choice in ["si", "su", "si"] { answer(choice, in: &session) }
        #expect(session.phase == .reveal)
        #expect(session.steps[0].result == .unfinished)
        #expect(answer("sa", in: &session) == .ignored)
        engine.advance(&session, at: now)
        #expect(session.currentStep?.itemID == "length.s.a")
    }

    @Test func skippingIsReportedAsUnfinished() {
        var session = firstSet()
        for _ in 0..<5 { engine.skip(&session, at: now) }
        #expect(session.isComplete)
        #expect(session.summary.unfinished == 5)
    }

    @Test func practisingAgainKeepsTheOriginalScore() throws {
        var session = firstSet()
        answer("si", in: &session)
        while !session.isComplete { try answerCorrectly(&session) }
        let summary = session.summary
        engine.practiseAgain(itemID: "short.s.a", in: &session, at: now)
        #expect(session.phase == .prompt)
        guard case .recorded(let attempt) = answer("su", in: &session) else {
            Issue.record("the extra try was not recorded")
            return
        }
        #expect(!attempt.isScored)
        #expect(session.summary == summary)
    }

    @Test func switchingToAnEarlierItemMidQuestionReturnsToTheQuestion() throws {
        var session = firstSet()
        try answerCorrectly(&session)
        engine.practiseAgain(itemID: "short.s.a", in: &session, at: now)
        try answerCorrectly(&session)
        #expect(session.currentStep?.itemID == "length.s.a")
        #expect(session.phase == .prompt)
    }

    @Test func followUpsAppearOnlyWhenTheyResolve() {
        for item in engine.catalog.items {
            var session = engine.start(topic: .mixed, itemIDs: [item.id], at: now)
            for followUp in engine.followUps(for: item.id) {
                let count = session.transcript.count
                engine.answer(followUp, for: item.id, in: &session)
                #expect(session.transcript.count == count + 1, "\(item.id) \(followUp)")
            }
        }
        #expect(engine.followUps(for: "missing").isEmpty)
    }

    @Test func everyStateSurvivesARelaunch() throws {
        var session = firstSet()
        func check(_ label: String) throws {
            let restored = try JSONDecoder().decode(PracticeSession.self, from: JSONEncoder().encode(session))
            #expect(restored == session, "\(label)")
        }
        engine.showHint(in: &session)
        session.draft = Draft(mode: .typing, typed: "s", editor: MarkEditor(text: "سَّ"))
        try check("prompt with a draft")
        answer("si", in: &session)
        try check("retry")
        answer("sa", in: &session)
        try check("feedback")
        engine.advance(&session, at: now)
        while !session.isComplete { try answerCorrectly(&session) }
        try check("complete")
    }

    @Test func privateWorkLeavesNoTrace() {
        var state = AppState()
        var session = firstSet(isPrivate: true)
        guard case .recorded(let attempt) = answer("si", in: &session) else {
            Issue.record("the answer was not recorded in memory")
            return
        }
        state.commit(attempt, session: session, today: today)
        state.store(session)
        #expect(state == AppState())
    }

    @Test func committingTwiceStoresOnce() {
        var state = AppState()
        var session = firstSet()
        guard case .recorded(let attempt) = answer("sa", in: &session) else { return }
        state.commit(attempt, session: session, today: today)
        state.commit(attempt, session: session, today: today)
        #expect(state.attempts.count == 1)
        #expect(state.review.states["short.s.a"]?.due == LocalDay(year: 2027, month: 1, day: 16))
    }

    @Test func deletingASessionKeepsLearningProgress() {
        var state = AppState()
        var session = firstSet()
        guard case .recorded(let attempt) = answer("si", in: &session) else { return }
        state.commit(attempt, session: session, today: today)
        state.notebooks = [Notebook(name: "Mine", itemIDs: ["short.s.a"], sessionIDs: [session.id], createdAt: now)]
        state.deleteSession(session.id)
        #expect(state.sessions.isEmpty && state.notebooks[0].sessionIDs.isEmpty)
        #expect(state.attempts.count == 1 && state.review.states.count == 1)
        state.notebooks = []
        #expect(state.review.states.count == 1)
    }

    @Test func plannerPutsTroublesomeItemsFirst() throws {
        let planner = SetPlanner(catalog: engine.catalog)
        var review = ReviewBook()
        #expect(planner.items(for: .shortVowels, review: review, isFirstSet: true, today: today) == Catalog.firstSet)
        #expect(planner.suggestedTopic(review: review) == .shortVowels)
        review.recordFirstTry(itemID: "short.l.u", correct: false, on: today)
        let tomorrow = today.adding(days: 1)
        let next = planner.items(for: .shortVowels, review: review, isFirstSet: false, today: tomorrow)
        #expect(next.first == "short.l.u" && Set(next).count == SetPlanner.setSize)
        #expect(planner.dueItems(review: review, today: today).isEmpty)
        for topic in Topic.allCases {
            #expect(planner.items(for: topic, review: review, isFirstSet: false, today: today).count == SetPlanner.setSize)
        }
    }
}

@Suite struct ReviewTests {
    let start = LocalDay(year: 2026, month: 12, day: 23)

    @Test func intervalsGrowOnlyWhenDue() {
        var book = ReviewBook()
        var day = start
        for interval in ReviewBook.intervals + [30] {
            book.recordFirstTry(itemID: "a", correct: true, on: day)
            #expect(book.states["a"]?.due == day.adding(days: interval))
            let due = day.adding(days: interval)
            if interval > 1 {
                book.recordFirstTry(itemID: "a", correct: true, on: day.adding(days: 1))
                #expect(book.states["a"]?.due == due)
            }
            day = due
        }
    }

    @Test func aMissStartsOverTomorrow() {
        var book = ReviewBook()
        book.recordFirstTry(itemID: "a", correct: true, on: start)
        book.recordFirstTry(itemID: "a", correct: true, on: start.adding(days: 1))
        book.recordFirstTry(itemID: "a", correct: false, on: start.adding(days: 4))
        #expect(book.states["a"]?.due == start.adding(days: 5))
        #expect(book.states["a"]?.streak == 0)
        #expect(book.due(on: start.adding(days: 4)).isEmpty)
        #expect(book.upcoming(after: start.adding(days: 4)) == ["a"])
        #expect(book.upcoming(after: start.adding(days: 5)).isEmpty)
        #expect(book.due(on: start.adding(days: 5)) == ["a"])
    }

    @Test func daysFollowTheLocalCalendarAcrossMidnightAndTimeZones() throws {
        var addis = Calendar(identifier: .gregorian)
        addis.timeZone = try #require(TimeZone(identifier: "Africa/Addis_Ababa"))
        var losAngeles = Calendar(identifier: .islamicUmmAlQura)
        losAngeles.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        let instant = try #require(ISO8601DateFormatter().date(from: "2026-12-31T21:30:00Z"))
        #expect(LocalDay(instant, in: addis) == LocalDay(year: 2027, month: 1, day: 1))
        #expect(LocalDay(instant, in: losAngeles) == LocalDay(year: 2026, month: 12, day: 31))
        #expect(LocalDay(instant.addingTimeInterval(-3600), in: addis) == LocalDay(year: 2026, month: 12, day: 31))
        #expect(LocalDay(year: 2028, month: 2, day: 28).adding(days: 1) == LocalDay(year: 2028, month: 2, day: 29))
    }
}
