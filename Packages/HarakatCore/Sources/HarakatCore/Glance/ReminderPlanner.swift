public struct ReminderTime: Codable, Equatable, Sendable {
    public var hour: Int
    public var minute: Int

    public static let evening = ReminderTime(hour: 19, minute: 0)

    public init(hour: Int, minute: Int) {
        self.hour = hour
        self.minute = minute
    }

    var minutes: Int { hour * 60 + minute }
}

public struct Reminder: Equatable, Sendable {
    public let day: LocalDay
    public let item: LessonItem?
    public let title: String
    public let body: String
}

public struct ReminderPlanner: Sendable {
    /// Someone who stops opening the app stops hearing from it.
    public static let days = 14

    private let catalog: Catalog

    public init(catalog: Catalog) { self.catalog = catalog }

    /// One a day at most, and only on days when something is due.
    public func reminders(review: ReviewBook, at time: ReminderTime, from today: LocalDay, now: ReminderTime) -> [Reminder] {
        (0..<Self.days).compactMap { offset in
            if offset == 0, now.minutes >= time.minutes { return nil }
            let day = today.adding(days: offset)
            let due = review.due(on: day).compactMap { catalog[$0] }
            guard !due.isEmpty else { return nil }
            let askable = due.filter(GlancePlanner.fits)
            return Self.reminder(on: day, item: askable.isEmpty ? nil : askable[offset % askable.count], dueCount: due.count)
        }
    }

    public func example(on day: LocalDay) -> Reminder {
        Self.reminder(on: day, item: Catalog.firstSet.lazy.compactMap { catalog[$0] }.first(where: GlancePlanner.fits), dueCount: 1)
    }

    private static func reminder(on day: LocalDay, item: LessonItem?, dueCount: Int) -> Reminder {
        let ready = dueCount == 1 ? "1 reading is ready to review." : "\(dueCount) readings are ready to review."
        guard let item else { return Reminder(day: day, item: nil, title: "Time to read", body: ready) }
        return Reminder(day: day, item: item, title: item.arabic, body: "Which sound is it? Hold to answer.\n\(ready)")
    }
}
