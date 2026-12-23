import HarakatCore
import HarakatShared
import Observation
import OSLog
import SwiftUI
import WidgetKit

@Observable
final class AppModel {
    enum Launch: Equatable {
        case loading, ready
        case blocked(title: String, message: String)
    }

    enum Tab: Hashable {
        case home, more
        case destination(Destination)
    }

    enum Sheet: Identifiable, Equatable {
        case topics, plus, listening, settings, letterChart, savedPicker, pasteWord, importText, scan, recorder, romanisationKey, answers
        case lens(Reading, Reading, hidesFirstSound: Bool = false)
        case addToNotebook(itemID: String?, sessionID: UUID?)
        case report(itemID: String)
        case example(String)

        var id: String {
            switch self {
            case .topics: "topics"
            case .plus: "plus"
            case .listening: "listening"
            case .settings: "settings"
            case .letterChart: "letterChart"
            case .savedPicker: "savedPicker"
            case .pasteWord: "pasteWord"
            case .importText: "importText"
            case .scan: "scan"
            case .recorder: "recorder"
            case .romanisationKey: "romanisationKey"
            case .answers: "answers"
            case .lens(let a, let b, let hides): "lens-\(a.arabic)-\(b.arabic)-\(hides)"
            case .addToNotebook(let item, let session): "notebook-\(item ?? "")-\(session?.uuidString ?? "")"
            case .report(let item): "report-\(item)"
            case .example(let item): "example-\(item)"
            }
        }
    }

    let catalog: Catalog
    let engine: SessionEngine
    let planner: SetPlanner
    let search: SearchIndex
    let haptics: HapticController
    let lab: LabModel
    let voice = DeviceVoice()
    let recorder = VoiceRecorder()

    private(set) var launch: Launch = .loading
    private(set) var state = AppState()
    private(set) var privateSession: PracticeSession?
    var recoveryMessage: String?
    var guidance: String?
    var isPractising = false
    var isSidebarOpen = false
    var tab: Tab = .home
    var sheet: Sheet?
    var renaming: UUID?
    var deleting: UUID?

    @ObservationIgnored private let store: any StateStore
    private let saves: SaveQueue
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar
    @ObservationIgnored private var draftSave: Task<Void, Never>?
    @ObservationIgnored let reminders: Reminders?
    @ObservationIgnored private var shared: Shared?
    @ObservationIgnored private var waitingLink: AppLink?

    /// What widgets and reminders are made from. They are only redone when it changes.
    private struct Shared: Equatable {
        let review: ReviewBook
        let reminder: ReminderTime?
        let today: LocalDay
    }
    @ObservationIgnored private let signposter = OSSignposter(subsystem: "dev.dawit.harakat", category: "practice")

    init(
        catalog: Catalog,
        store: any StateStore,
        haptics: any HapticEngine,
        reminders: Reminders? = nil,
        now: @escaping () -> Date = { Date() },
        calendar: @escaping () -> Calendar = { .autoupdatingCurrent }
    ) {
        self.catalog = catalog
        self.store = store
        self.reminders = reminders
        saves = SaveQueue(store: store)
        self.now = now
        self.calendar = calendar
        engine = SessionEngine(catalog: catalog)
        planner = SetPlanner(catalog: catalog)
        search = SearchIndex(catalog: catalog)
        let controller = HapticController(engine: haptics)
        self.haptics = controller
        lab = LabModel(haptics: controller)
        recorder.onRecordingChange = { controller.isSuspended = $0 }
        reminders?.onOpen = { [weak self] in self?.follow($0) }
    }

    var today: LocalDay { LocalDay(now(), in: calendar()) }
    var preferences: Preferences { state.preferences }
    var saveFailed: Bool { saves.hasFailed }

    func load() async {
        guard launch == .loading else { return }
        VoiceRecorder.deleteAll()
        do {
            let loaded = try await store.load()
            state = loaded.state
            switch loaded.origin {
            case .fresh, .saved: break
            case .recoveredFromBackup:
                recoveryMessage = "Your last save was damaged, so Harakat opened the one before it. Your latest answer may be missing."
            case .startedOver:
                recoveryMessage = "Your saved progress was damaged and couldn’t be opened. Harakat kept that file and started a new one."
            }
        } catch StateStoreProblem.madeByNewerVersion {
            launch = .blocked(
                title: "Update Harakat to continue",
                message: "Your progress was saved by a newer version of the app. Nothing has been changed."
            )
            return
        } catch {
            launch = .blocked(
                title: "Your progress can’t be opened",
                message: "Free some space on this iPhone, then open Harakat again. Nothing has been changed."
            )
            return
        }
        launch = .ready
        haptics.isEnabled = state.preferences.hapticsEnabled
        if let active = state.session(state.activeSessionID), !active.isComplete {
            isPractising = true
        } else if !state.hasPractised {
            startSet(.shortVowels)
        }
        shareProgress()
        if let link = waitingLink {
            waitingLink = nil
            follow(link)
        }
    }

    func shareProgress() {
        guard let reminders, launch == .ready else { return }
        let next = Shared(review: state.review, reminder: state.preferences.reminder, today: today)
        guard next != shared else { return }
        if next.review != shared?.review {
            SharedReview.write(next.review)
            WidgetCenter.shared.reloadAllTimelines()
        }
        shared = next
        let clock = calendar().dateComponents([.hour, .minute], from: now())
        reminders.schedule(
            next.review, at: next.reminder, today: next.today,
            now: ReminderTime(hour: clock.hour ?? 0, minute: clock.minute ?? 0)
        )
    }

    func sendExampleReminder() { reminders?.sendExample(today: today) }

    func updatePreferences(_ change: (inout Preferences) -> Void) {
        change(&state.preferences)
        if haptics.isEnabled != state.preferences.hapticsEnabled {
            haptics.isEnabled = state.preferences.hapticsEnabled
        }
        persist()
    }

    func updateState(_ change: (inout AppState) -> Void) {
        change(&state)
        persist()
    }

    func persist() {
        guard launch == .ready else { return }
        saves.save(state)
        shareProgress()
    }

    func finishSaving() async {
        draftSave?.cancel()
        persist()
        await saves.finish()
    }
}

extension AppModel {
    var session: PracticeSession? { privateSession ?? state.session(state.activeSessionID) }

    var currentItem: LessonItem? { session?.currentStep.flatMap { catalog[$0.itemID] } }


    var resumable: PracticeSession? {
        state.sessions.filter { !$0.isComplete && !$0.isArchived && !$0.isUntouched }.max { $0.updatedAt < $1.updatedAt }
    }

    func startSet(_ topic: Topic, isPrivate: Bool = false) {
        let items = planner.items(
            for: topic, review: state.review, isFirstSet: !state.hasPractised, today: today
        )
        open(engine.start(topic: topic, itemIDs: items, isPrivate: isPrivate, at: now()))
    }

    func startReview() {
        let items = planner.dueItems(review: state.review, today: today)
        guard !items.isEmpty else { return }
        open(engine.start(topic: .mixed, itemIDs: items, title: "Due today", at: now()))
    }

    /// Opens what a widget or a reminder points at. A set in progress stays in the list to resume.
    func follow(_ link: AppLink) {
        guard launch == .ready else {
            waitingLink = link
            return
        }
        sheet = nil
        switch link {
        case .review(let first):
            let due = planner.dueItems(review: state.review, today: today, first: first)
            if !due.isEmpty {
                open(engine.start(topic: .mixed, itemIDs: due, title: "Due today", at: now()))
            } else if let first, catalog[first] != nil {
                practise([first], title: "One reading")
            }
        case .answer(let itemID, let choiceID):
            guard let item = catalog[itemID], item.choices.contains(where: { $0.id == choiceID }) else { return }
            practise([itemID], title: "One reading")
            submit(.choice(choiceID))
        }
    }

    func practise(_ itemIDs: [String], title: String) {
        guard !itemIDs.isEmpty else { return }
        open(engine.start(topic: .mixed, itemIDs: itemIDs, title: title, at: now()))
    }

    func resume(_ id: UUID) {
        guard state.session(id) != nil else { return }
        endPrivateSession()
        if state.activeSessionID != id { dropUntouchedSession() }
        state.activeSessionID = id
        showPractice()
        persist()
    }

    func leavePractice() {
        stopSensoryOutput()
        if privateSession == nil {
            dropUntouchedSession()
            state.activeSessionID = nil
        }
        endPrivateSession()
        isPractising = false
        tab = .home
        persist()
    }

    private func open(_ session: PracticeSession) {
        dropUntouchedSession()
        if session.isPrivate {
            privateSession = session
        } else {
            privateSession = nil
            state.store(session)
            state.activeSessionID = session.id
            persist()
        }
        showPractice()
    }

    private func showPractice() {
        guidance = nil
        isPractising = true
        isSidebarOpen = false
        tab = .home
    }

    private func dropUntouchedSession() {
        if let current = state.session(state.activeSessionID), current.isUntouched, !current.isPinned {
            state.deleteSession(current.id)
        }
    }

    private func endPrivateSession() {
        privateSession = nil
        guidance = nil
    }

    private func change(_ body: (inout PracticeSession) -> Void) {
        if var current = privateSession {
            body(&current)
            privateSession = current
        } else if var current = state.session(state.activeSessionID) {
            body(&current)
            state.store(current)
        }
    }

    func submit(_ submission: Submission) {
        let interval = signposter.beginInterval("feedback")
        defer { signposter.endInterval("feedback", interval) }
        guard var current = session else { return }
        switch engine.submit(submission, id: UUID(), to: &current, at: now()) {
        case .ignored:
            break
        case .guidance(let message):
            guidance = message
            UIAccessibility.post(notification: .announcement, argument: message)
        case .recorded(let attempt):
            guidance = nil
            if current.isPrivate {
                privateSession = current
            } else {
                state.commit(attempt, session: current, today: today)
                persist()
            }
            play(attempt.isCorrect ? .correct : .retry, interaction: attempt.id)
        }
    }

    func advance() {
        change { engine.advance(&$0, at: now()) }
        finishStep()
    }

    func skip() {
        change { engine.skip(&$0, at: now()) }
        finishStep()
    }

    private func finishStep() {
        guidance = nil
        voice.stop()
        if session?.isComplete == true { play(.completed) }
        persist()
    }

    func showHint() {
        change { engine.showHint(in: &$0) }
        persist()
    }

    func answer(_ followUp: SessionEngine.FollowUp, for itemID: String) {
        change { engine.answer(followUp, for: itemID, in: &$0) }
        persist()
    }

    func practiseAgain(_ itemID: String) {
        change { engine.practiseAgain(itemID: itemID, in: &$0, at: now()) }
        guidance = nil
        persist()
    }

    func updateDraft(_ body: (inout Draft) -> Void) {
        change { body(&$0.draft) }
        guidance = nil
        saveSoon()
    }

    private func saveSoon() {
        guard privateSession == nil else { return }
        draftSave?.cancel()
        draftSave = Task {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            persist()
        }
    }
}

extension AppModel {
    func toggleSaved(_ itemID: String) {
        let isSaving = !state.savedItems.contains(itemID)
        updateState { $0.toggleSaved(itemID) }
        if isSaving { play(.saved) }
    }

    func addNotebook(named name: String) -> UUID {
        let notebook = Notebook(name: name, createdAt: now())
        updateState { $0.notebooks.append(notebook) }
        return notebook.id
    }

    func add(_ itemID: String, to notebook: UUID) {
        updateState { state in
            guard let index = state.notebooks.firstIndex(where: { $0.id == notebook }),
                  !state.notebooks[index].itemIDs.contains(itemID) else { return }
            state.notebooks[index].itemIDs.append(itemID)
        }
        play(.saved)
    }

    func addNote(_ text: String) {
        updateState { $0.notes.insert(PersonalNote(text: text, createdAt: now()), at: 0) }
    }

    func reportIssue(_ text: String, for itemID: String) {
        updateState { $0.issues.append(ContentIssue(itemID: itemID, text: text, createdAt: now())) }
    }

    func noteHaptic(_ subject: String, _ answer: String) {
        updateState { $0.hapticNotes.append(HapticNote(subject: subject, answer: answer, createdAt: now())) }
    }

    func saveRecipe(_ recipe: HapticRecipe, beats: [Double] = []) {
        updateState { state in
            if let index = state.recipes.firstIndex(where: { $0.id == recipe.id }) {
                state.recipes[index] = recipe
            } else {
                state.recipes.append(recipe)
            }
            state.recipeBeats[recipe.id] = beats.isEmpty ? nil : beats
        }
    }

    func deleteRecipe(_ id: String) {
        updateState { state in
            state.recipes.removeAll { $0.id == id }
            state.recipeBeats[id] = nil
            state.favouriteRecipes.removeAll { $0 == id }
            if state.preferences.soundLensRecipe == id { state.preferences.soundLensRecipe = nil }
            state.preferences.lessonHaptics.overrides = state.preferences.lessonHaptics.overrides.filter { $0.value != id }
        }
    }

    func play(_ action: LessonAction, interaction: UUID? = nil) {
        guard let pattern = preferences.lessonHaptics.pattern(for: action, recipe: state.recipe) else { return }
        Task { await haptics.play(pattern, label: action.title, interaction: interaction) }
    }

    func rhythm(for reading: Reading) -> HapticPattern {
        let texture = preferences.soundLensRecipe.flatMap(state.recipe).flatMap { SoundRhythm.Texture($0.pattern) }
        return SoundRhythm.pattern(for: reading.segments, style: preferences.rhythmStyle, texture: texture)
    }

    func canSpeak(_ item: LessonItem) -> Bool {
        preferences.usesDeviceVoice && !item.isFragment && voice.arabicVoice != nil
    }

    func stopSensoryOutput() {
        lab.stop()
        voice.stop()
    }
}
