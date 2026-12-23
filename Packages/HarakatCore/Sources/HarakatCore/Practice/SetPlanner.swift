public struct SetPlanner: Sendable {
    public static let setSize = 5

    public let catalog: Catalog

    public init(catalog: Catalog) {
        self.catalog = catalog
    }

    public func items(for topic: Topic, review: ReviewBook, isFirstSet: Bool, today: LocalDay) -> [String] {
        if isFirstSet, topic == .shortVowels { return Catalog.firstSet }

        let pool = catalog.items(in: topic)
        let due = Set(review.due(on: today))
        let dueItems = review.due(on: today).filter { id in pool.contains { $0.id == id } }
        let unseen = interleaved(pool.filter { review.states[$0.id] == nil }, topic: topic)
        let resting = pool.filter { review.states[$0.id] != nil && !due.contains($0.id) }
            .sorted { lhs, rhs in
                guard let left = review.states[lhs.id], let right = review.states[rhs.id] else { return false }
                return (left.streak, -left.misses, lhs.id) < (right.streak, -right.misses, rhs.id)
            }
            .map(\.id)
        return Array((dueItems + unseen + resting).prefix(Self.setSize))
    }

    public func dueItems(review: ReviewBook, today: LocalDay, first: String? = nil) -> [String] {
        let due = review.due(on: today).filter { catalog[$0] != nil }
        let lead = due.filter { $0 == first }
        return Array((lead + due.filter { $0 != first }).prefix(Self.setSize))
    }

    public func suggestedTopic(review: ReviewBook) -> Topic {
        Topic.allCases.first { topic in
            topic != .mixed && catalog.items(in: topic).contains { review.states[$0.id] == nil }
        } ?? .mixed
    }

    private func interleaved(_ items: [LessonItem], topic: Topic) -> [String] {
        guard topic.units.count > 1 else { return items.map(\.id) }
        var queues = topic.units.map { unit in items.filter { $0.unit == unit }.map(\.id)[...] }
        var result: [String] = []
        while queues.contains(where: { !$0.isEmpty }) {
            for index in queues.indices {
                if let next = queues[index].popFirst() { result.append(next) }
            }
        }
        return result
    }
}
