import HarakatCore
import HarakatShared
import SwiftUI
import WidgetKit

@main
struct HarakatWidgets: WidgetBundle {
    var body: some Widget { ReadingWidget() }
}

struct ReadingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "reading", provider: ReadingTimeline()) { entry in
            ReadingView(glance: entry.glance)
                .containerBackground(Color.ground, for: .widget)
                .widgetURL(entry.glance?.link.url)
        }
        .configurationDisplayName("A reading")
        .description("One reading at a time, and how many are ready to review.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

nonisolated struct ReadingEntry: TimelineEntry {
    let date: Date
    let glance: Glance?
}

nonisolated struct ReadingTimeline: TimelineProvider {
    func placeholder(in context: Context) -> ReadingEntry { entries(for: ReviewBook(), at: [.now])[0] }

    func getSnapshot(in context: Context, completion: @escaping (ReadingEntry) -> Void) {
        completion(entries(for: SharedReview.read(), at: [.now])[0])
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ReadingEntry>) -> Void) {
        let dates = (try? Catalog.bundled()).map { GlancePlanner(catalog: $0).dates(from: .now) } ?? [.now]
        completion(Timeline(entries: entries(for: SharedReview.read(), at: dates), policy: .atEnd))
    }

    private func entries(for review: ReviewBook, at dates: [Date]) -> [ReadingEntry] {
        let planner = (try? Catalog.bundled()).map(GlancePlanner.init)
        return dates.map { date in
            ReadingEntry(date: date, glance: planner?.glance(review: review, at: date, calendar: .autoupdatingCurrent))
        }
    }
}
