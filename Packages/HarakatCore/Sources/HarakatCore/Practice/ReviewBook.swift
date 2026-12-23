public struct ReviewState: Codable, Equatable, Sendable {
    public var streak: Int
    public var due: LocalDay
    public var lastPractised: LocalDay
    public var misses: Int
}

public struct ReviewBook: Codable, Equatable, Sendable {
    public static let intervals = [1, 3, 7, 14, 30]

    public private(set) var states: [String: ReviewState] = [:]

    public init() {}

    public mutating func recordFirstTry(itemID: String, correct: Bool, on today: LocalDay) {
        let previous = states[itemID]
        let misses = previous?.misses ?? 0
        guard correct else {
            states[itemID] = ReviewState(
                streak: 0, due: today.adding(days: 1), lastPractised: today, misses: misses + 1
            )
            return
        }
        if let previous, previous.due > today { return }
        let streak = (previous?.streak ?? 0) + 1
        let interval = Self.intervals[min(streak, Self.intervals.count) - 1]
        states[itemID] = ReviewState(
            streak: streak, due: today.adding(days: interval), lastPractised: today, misses: misses
        )
    }

    public func due(on today: LocalDay) -> [String] { items { $0 <= today } }
    public func upcoming(after today: LocalDay) -> [String] { items { $0 > today } }

    private func items(where isWanted: (LocalDay) -> Bool) -> [String] {
        states.filter { isWanted($0.value.due) }
            .sorted { ($0.value.due, -$0.value.misses, $0.key) < ($1.value.due, -$1.value.misses, $1.key) }
            .map(\.key)
    }

    public var nextDue: LocalDay? { states.values.map(\.due).min() }

    public mutating func reset() { states = [:] }
}
