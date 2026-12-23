import Foundation

/// One reading to look at, and how many are waiting. It never holds the answer in words.
public struct Glance: Equatable, Sendable {
    public let item: LessonItem
    /// Nil when the widget has no way to read the review dates.
    public let dueCount: Int?

    public var link: AppLink { .review(first: item.id) }

    public var due: String? { dueCount.flatMap { $0 == 0 ? nil : "\($0) to review" } }
    public var summary: String { due ?? "Which sound?" }
    public var line: String { due ?? (dueCount == 0 ? "Nothing due" : "Which sound is it?") }
}

public struct GlancePlanner: Sendable {
    public static let hoursPerReading = 3
    private static let mostLetters = 6

    private let catalog: Catalog

    public init(catalog: Catalog) { self.catalog = catalog }

    /// Readings waiting for review come first, then ones already met, then the first lesson.
    public func glance(review known: ReviewBook?, at date: Date, calendar: Calendar) -> Glance? {
        let today = LocalDay(date, in: calendar)
        let review = known ?? ReviewBook()
        let due = review.due(on: today).filter { catalog[$0] != nil }
        let pools = [due, review.upcoming(after: today), Catalog.firstSet]
        let pool = pools.lazy.map { $0.compactMap { catalog[$0] }.filter(Self.fits) }.first { !$0.isEmpty }
        guard let pool else { return nil }
        let slot = Int(date.timeIntervalSince1970) / (Self.hoursPerReading * 3600)
        return Glance(item: pool[slot % pool.count], dueCount: known == nil ? nil : due.count)
    }

    /// Now, then each time the reading changes, for one day.
    public func dates(from date: Date) -> [Date] {
        let step = Double(Self.hoursPerReading * 3600)
        let next = (date.timeIntervalSince1970 / step).rounded(.down) * step + step
        return [date] + (0..<(24 / Self.hoursPerReading)).map { Date(timeIntervalSince1970: next + Double($0) * step) }
    }

    static func fits(_ item: LessonItem) -> Bool {
        item.kind == .read && !item.arabic.contains(" ") && Arabic.clusters(in: item.arabic).count <= mostLetters
    }
}
