import Foundation
import Testing
@testable import HarakatCore

struct GlanceTests {
    private let catalog: Catalog
    private let today = LocalDay(year: 2026, month: 12, day: 23)
    private let morning = ReminderTime(hour: 9, minute: 0)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }

    init() throws { catalog = try Catalog.bundled() }

    private func date(_ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)) ?? .distantPast
    }

    private func missed(_ ids: String...) -> ReviewBook {
        var book = ReviewBook()
        for id in ids { book.recordFirstTry(itemID: id, correct: false, on: today) }
        return book
    }

    @Test func linksSurviveTheTrip() throws {
        for link in [AppLink.review(first: nil), .review(first: "short.s.a"), .answer(itemID: "short.s.a", choiceID: "a b&c=ā")] {
            #expect(AppLink(try #require(link.url)) == link)
        }
    }

    @Test func strangeLinksAreRefused() throws {
        for text in ["https://review", "harakat://delete", "harakat://answer?item=short.s.a", "harakat:"] {
            #expect(AppLink(try #require(URL(string: text))) == nil)
        }
    }

    @Test func aNewcomerSeesTheFirstLesson() throws {
        let glance = try #require(GlancePlanner(catalog: catalog).glance(review: ReviewBook(), at: date(23), calendar: calendar))
        #expect(Catalog.firstSet.contains(glance.item.id))
        #expect(glance.dueCount == 0 && glance.summary == "Which sound?")
    }

    @Test func aWidgetThatCannotSeeReviewsNeverSaysNothingIsDue() throws {
        let planner = GlancePlanner(catalog: catalog)
        let blind = try #require(planner.glance(review: nil, at: date(23), calendar: calendar))
        let clear = try #require(planner.glance(review: ReviewBook(), at: date(23), calendar: calendar))
        #expect(blind.item == clear.item && blind.due == nil)
        #expect(blind.line != "Nothing due" && clear.line == "Nothing due")
    }

    @Test func aMissedReadingComesUpTheNextDay() throws {
        let planner = GlancePlanner(catalog: catalog), book = missed("sun.shams")
        let before = try #require(planner.glance(review: book, at: date(23), calendar: calendar))
        let after = try #require(planner.glance(review: book, at: date(24), calendar: calendar))
        #expect(before.dueCount == 0)
        #expect(after.dueCount == 1 && after.item.id == "sun.shams")
    }

    @Test func onlyReadingsThatFitAreShown() throws {
        let book = missed("phrase.salaam", "short.t.i", "short.s.u")
        for date in GlancePlanner(catalog: catalog).dates(from: date(24)) {
            let glance = try #require(GlancePlanner(catalog: catalog).glance(review: book, at: date, calendar: calendar))
            #expect(glance.item.id == "short.s.u" && glance.dueCount == 3)
        }
    }

    @Test func theReadingChangesDuringTheDay() {
        let planner = GlancePlanner(catalog: catalog), dates = GlancePlanner(catalog: catalog).dates(from: date(23, hour: 10))
        #expect(dates.count == 9 && dates == dates.sorted() && Set(dates).count == 9)
        #expect(Set(dates.compactMap { planner.glance(review: ReviewBook(), at: $0, calendar: calendar)?.item.id }).count > 1)
    }

    @Test func remindersStartWhenSomethingIsDueAndStopAfterTwoWeeks() {
        let planner = ReminderPlanner(catalog: catalog)
        #expect(planner.reminders(review: ReviewBook(), at: .evening, from: today, now: morning).isEmpty)
        let planned = planner.reminders(review: missed("short.s.i", "short.s.u"), at: .evening, from: today, now: morning)
        #expect(planned.first?.day == today.adding(days: 1))
        #expect(planned.last?.day == today.adding(days: ReminderPlanner.days - 1))
        #expect(planned.first?.body.contains("2 readings are ready") == true)
    }

    @Test func aTimeThatHasPassedWaitsForTomorrow() {
        let planner = ReminderPlanner(catalog: catalog), tomorrow = today.adding(days: 1), book = missed("short.s.i")
        let early = planner.reminders(review: book, at: .evening, from: tomorrow, now: morning)
        let late = planner.reminders(review: book, at: .evening, from: tomorrow, now: .evening)
        #expect(early.first?.day == tomorrow && late.first?.day == tomorrow.adding(days: 1))
    }

    @Test func aReminderNeverGivesTheAnswer() throws {
        for item in catalog.items where GlancePlanner.fits(item) {
            #expect((2...4).contains(item.choices.count))
            var book = ReviewBook()
            book.recordFirstTry(itemID: item.id, correct: false, on: today)
            let reminder = try #require(ReminderPlanner(catalog: catalog).reminders(review: book, at: .evening, from: today, now: morning).first)
            #expect(!"\(reminder.title) \(reminder.body)".split(separator: " ").contains { $0 == item.romanised })
        }
    }

    @Test func settingsSavedBeforeRemindersStillOpen() throws {
        let data = try JSONEncoder().encode(Preferences())
        #expect(!String(decoding: data, as: UTF8.self).contains("reminder"))
        #expect(try JSONDecoder().decode(Preferences.self, from: data).reminder == nil)
    }
}
