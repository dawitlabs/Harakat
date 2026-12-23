import Foundation
import Synchronization
import Testing
@testable import HarakatCore

@Suite struct StorageTests {
    let folder = FileManager.default.temporaryDirectory.appending(path: "harakat-\(UUID().uuidString)")
    var file: URL { folder.appending(path: "progress.json") }

    let notebookID = UUID()

    func sample(named name: String = "One") -> AppState {
        var state = AppState()
        state.notebooks = [Notebook(id: notebookID, name: name, createdAt: Date(timeIntervalSince1970: 1_800_000_000.25))]
        state.preferences.lessonHaptics.overrides = [.correct: "snap"]
        return state
    }

    @Test func savesAndRestoresExactly() async throws {
        let store = FileStateStore(directory: folder)
        #expect(try await store.load() == StateLoad(state: AppState(), origin: .fresh))
        try await store.save(sample())
        #expect(try await store.load() == StateLoad(state: sample(), origin: .saved))
        try FileManager.default.removeItem(at: folder)
    }

    @Test func aDamagedFileFallsBackToTheBackup() async throws {
        let store = FileStateStore(directory: folder)
        _ = try await store.load()
        try await store.save(sample(named: "Older"))
        try await store.save(sample(named: "Newer"))
        try Data("{ not json".utf8).write(to: file)
        #expect(try await store.load() == StateLoad(state: sample(named: "Older"), origin: .recoveredFromBackup))
        let kept = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(kept.contains { $0.hasPrefix("progress.damaged-") })
        try FileManager.default.removeItem(at: folder)
    }

    @Test func aNewerFileIsRefusedAndLeftAlone() async throws {
        let store = FileStateStore(directory: folder)
        _ = try await store.load()
        let newer = Data(#"{"version": 99}"#.utf8)
        try newer.write(to: file)
        await #expect(throws: StateStoreProblem.madeByNewerVersion(99)) { try await store.load() }
        await #expect(throws: StateStoreProblem.saveBeforeLoad) { try await store.save(AppState()) }
        #expect(try Data(contentsOf: file) == newer)
        try FileManager.default.removeItem(at: folder)
    }

    @Test func aFailedWriteKeepsTheLastGoodFile() async throws {
        struct DiskFull: Error {}
        let isFull = Mutex(false)
        let store = FileStateStore(directory: folder) { data, url in
            if isFull.withLock({ $0 }), url.lastPathComponent == "progress.json" { throw DiskFull() }
            try data.write(to: url, options: .atomic)
        }
        _ = try await store.load()
        try await store.save(sample(named: "Kept"))
        isFull.withLock { $0 = true }
        await #expect(throws: DiskFull.self) { try await store.save(sample(named: "Lost")) }
        #expect(try await store.load().state == sample(named: "Kept"))
        try FileManager.default.removeItem(at: folder)
    }

    @Test func aThousandSessionsStayQuick() async throws {
        let engine = SessionEngine(catalog: try Catalog.bundled())
        var state = AppState()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        for _ in 0..<1_000 {
            var session = engine.start(topic: .shortVowels, itemIDs: Catalog.firstSet, at: now)
            guard case .recorded(let attempt) = engine.submit(.choice("si"), id: UUID(), to: &session, at: now) else { continue }
            state.commit(attempt, session: session, today: LocalDay(year: 2027, month: 1, day: 15))
        }
        let store = FileStateStore(directory: folder)
        _ = try await store.load()
        let clock = ContinuousClock()
        let saving = try await clock.measure { try await store.save(state) }
        var restored: StateLoad?
        let loading = try await clock.measure { restored = try await store.load() }
        #expect(restored?.state == state)
        print("1000 sessions, debug build: save \(saving), load \(loading)")
        #expect(saving < .seconds(5) && loading < .seconds(5))
        try FileManager.default.removeItem(at: folder)
    }

    @Test func resettingProgressKeepsSettingsAndSavedWork() {
        var state = sample()
        state.savedItems = ["short.s.a"]
        state.resetProgress()
        #expect(state == { var kept = sample(); kept.savedItems = ["short.s.a"]; return kept }())
    }

    @Test func pinsStopAtTwo() {
        var preferences = Preferences()
        preferences.togglePin(.hapticsLab)
        #expect(preferences.pinned == [.lessons, .review])
        preferences.togglePin(.lessons)
        preferences.togglePin(.hapticsLab)
        #expect(preferences.pinned == [.review, .hapticsLab])
    }
}
