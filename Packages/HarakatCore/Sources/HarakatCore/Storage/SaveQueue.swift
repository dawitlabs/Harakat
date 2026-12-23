import Observation

@MainActor
@Observable
public final class SaveQueue {
    public private(set) var hasFailed = false

    @ObservationIgnored private let store: any StateStore
    @ObservationIgnored private var pending: AppState?
    @ObservationIgnored private var writing: Task<Void, Never>?

    public init(store: any StateStore) { self.store = store }

    public func save(_ state: AppState) {
        pending = state
        guard writing == nil else { return }
        writing = Task {
            while let next = pending {
                pending = nil
                do {
                    try await store.save(next)
                    hasFailed = false
                } catch {
                    if pending == nil { pending = next }
                    hasFailed = true
                    break
                }
            }
            writing = nil
        }
    }

    public func finish() async { await writing?.value }
}
