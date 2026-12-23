import HarakatCore
import HarakatShared
import SwiftUI
import WidgetKit

struct ReadingView: View {
    @Environment(\.widgetFamily) private var family
    let glance: Glance?

    var body: some View {
        if let glance {
            reading(glance)
                .environment(\.layoutDirection, .leftToRight)
                .environment(\.locale, Locale(identifier: "en"))
        } else {
            Text("Open Harakat").font(.headline)
        }
    }

    @ViewBuilder
    private func reading(_ glance: Glance) -> some View {
        switch family {
        case .accessoryInline:
            Text(verbatim: glance.dueCount == 0 ? "Harakat: nothing due" : "Harakat: \(glance.summary)")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                WidgetLetter(text: glance.item.arabic, isOnLockScreen: true).padding(11)
            }
        case .accessoryRectangular:
            HStack(spacing: 10) {
                WidgetLetter(text: glance.item.arabic, isOnLockScreen: true).frame(maxWidth: 72)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Which sound?").font(.headline)
                    Text(verbatim: glance.dueCount == 0 ? "Tap to answer" : glance.summary).font(.subheadline)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .systemMedium:
            HStack(spacing: 16) {
                small(glance)
                VStack(spacing: 6) { ForEach(glance.item.choices) { choice($0, of: glance.item) } }
            }
        default:
            small(glance)
        }
    }

    private func small(_ glance: Glance) -> some View {
        VStack(spacing: 10) {
            WidgetLetter(text: glance.item.arabic).frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(verbatim: glance.summary)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    @ViewBuilder
    private func choice(_ choice: Choice, of item: LessonItem) -> some View {
        if let url = AppLink.answer(itemID: item.id, choiceID: choice.id).url {
            Link(destination: url) {
                Text(verbatim: choice.label)
                    .font(.title3.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.surface, in: .rect(cornerRadius: 14, style: .continuous))
            }
        }
    }
}

/// The Lock Screen has no colour, so there the mark stands out by being brighter than its letter.
private struct WidgetLetter: View {
    let text: String
    var isOnLockScreen = false

    var body: some View {
        let form = LetterForms.form(text)
        ZStack {
            GlyphShape(outline: form.letters, box: form.bounds)
                .fill(isOnLockScreen ? Color.primary.opacity(0.7) : .ink)
            GlyphShape(outline: form.marks, box: form.bounds)
                .fill(isOnLockScreen ? Color.primary : .mark)
                .widgetAccentable()
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: SpokenForm.describe(text)))
    }
}
