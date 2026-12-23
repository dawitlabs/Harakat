import Foundation
import Testing
@testable import HarakatCore

private actor GatedStore: StateStore {
    private(set) var written: [AppState] = []
    private var failures: Int
    private var isOpen: Bool
    private var waiting: [CheckedContinuation<Void, Never>] = []

    init(failures: Int = 0, isOpen: Bool = true) {
        self.failures = failures
        self.isOpen = isOpen
    }

    func load() throws -> StateLoad { StateLoad(state: AppState(), origin: .fresh) }

    func save(_ state: AppState) async throws {
        if !isOpen { await withCheckedContinuation { waiting.append($0) } }
        if failures > 0 {
            failures -= 1
            throw CocoaError(.fileWriteOutOfSpace)
        }
        written.append(state)
    }

    func open() {
        isOpen = true
        waiting.forEach { $0.resume() }
        waiting = []
    }

    var hasWaiter: Bool { !waiting.isEmpty }
}

@MainActor
@Suite struct SaveQueueTests {
    private func state(saving ids: String...) -> AppState {
        var state = AppState()
        state.savedItems = ids
        return state
    }

    @Test func changesMadeDuringAWriteCollapseIntoTheNewest() async {
        let store = GatedStore(isOpen: false)
        let queue = SaveQueue(store: store)
        queue.save(state(saving: "first"))
        while await !store.hasWaiter { await Task.yield() }
        queue.save(state(saving: "second"))
        queue.save(state(saving: "third"))
        await store.open()
        await queue.finish()
        #expect(await store.written.map(\.savedItems) == [["first"], ["third"]])
        #expect(!queue.hasFailed)
    }

    @Test func aFailedWriteIsReportedAndTheNextOneRecovers() async {
        let store = GatedStore(failures: 1)
        let queue = SaveQueue(store: store)
        queue.save(state(saving: "answer"))
        await queue.finish()
        #expect(queue.hasFailed)
        #expect(await store.written.isEmpty)

        queue.save(state(saving: "answer"))
        await queue.finish()
        #expect(!queue.hasFailed)
        #expect(await store.written.map(\.savedItems) == [["answer"]])
    }

    @Test func anAbandonedDraftCountsAsWork() {
        let engine = SessionEngine(catalog: try! Catalog.bundled())
        var session = engine.start(topic: .shortVowels, itemIDs: Catalog.firstSet, at: Date(timeIntervalSince1970: 0))
        #expect(session.isUntouched)
        session.draft.typed = "s"
        #expect(!session.isUntouched)
        session.draft.typed = ""
        session.draft.editor.insert(.alif)
        #expect(!session.isUntouched)
        session.draft.editor.undo()
        #expect(session.isUntouched)
        engine.skip(&session, at: Date(timeIntervalSince1970: 1))
        #expect(!session.isUntouched)
    }
}
