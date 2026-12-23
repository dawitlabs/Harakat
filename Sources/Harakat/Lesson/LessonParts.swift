import HarakatCore
import SwiftUI

struct LessonTopBar: View {
    let session: PracticeSession
    let close: () -> Void

    private var isOnFlood: Bool { session.phase != .prompt && session.phase != .retry }
    private var ink: Color { isOnFlood ? .inkOnMark : .lessonInk }

    var body: some View {
        HStack(spacing: 10) {
            Button("Close lesson", systemImage: "xmark", action: close)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .frame(width: Space.hitTarget, height: Space.hitTarget)
                .contentShape(.rect)
            HStack(spacing: 6) {
                ForEach(Array(session.steps.enumerated()), id: \.element.id) { index, _ in
                    Capsule().opacity(index <= session.currentIndex ? 1 : 0.16).frame(height: 4)
                }
            }
            .padding(.trailing, 12)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: "Question \(session.currentIndex + 1) of \(session.steps.count)"))
        }
        .foregroundStyle(ink)
        .buttonStyle(LessonPressStyle())
        .padding(.bottom, 14)
    }
}

struct LessonChoices: View {
    let item: LessonItem
    let tried: Set<String>
    let selected: String?
    let choose: (Choice) -> Void

    private static let shortLabel = 5

    private var showsLetters: Bool { item.kind == .choose || item.kind == .edit }
    private var isStacked: Bool {
        let longest = item.choices.map(\.label.count).max() ?? 0
        return !showsLetters && longest > Self.shortLabel
    }

    var body: some View {
        let layout = isStacked ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            ForEach(item.choices) { choice in
                Button { choose(choice) } label: { label(choice) }
                    .buttonStyle(LessonPressStyle())
                    .disabled(tried.contains(choice.id))
                    .opacity(tried.contains(choice.id) && selected != choice.id ? 0.35 : 1)
                    .accessibilityLabel(Text(verbatim: spoken(choice)))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func label(_ choice: Choice) -> some View {
        let isSelected = selected == choice.id
        let ink = isSelected ? Color.lessonGround : Color.lessonInk
        return VStack(spacing: 6) {
            if showsLetters, let arabic = choice.arabic {
                LetterView(text: arabic, neighbours: item.choices.compactMap(\.arabic), ink: ink)
                    .frame(height: 76)
                    .padding(.horizontal, 10)
                if item.kind == .edit {
                    Text(verbatim: choice.label)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
            } else {
                Text(verbatim: choice.label)
                    .font(isStacked ? .title2.weight(.semibold) : .system(size: 36, weight: .semibold))
                    .minimumScaleFactor(0.6)
                    .multilineTextAlignment(.center)
            }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: isStacked ? 64 : 112)
        .background(isSelected ? Color.lessonInk : Color.lessonSurface, in: .rect(cornerRadius: isStacked ? 28 : 32, style: .continuous))
    }

    private func spoken(_ choice: Choice) -> String {
        guard showsLetters, let arabic = choice.arabic else { return choice.label }
        let described = SpokenForm.describe(arabic)
        return item.kind == .edit ? "\(choice.label), \(described)" : described
    }
}

struct LessonFinish: View {
    @Environment(AppModel.self) private var model
    let session: PracticeSession
    let again: () -> Void
    let close: () -> Void

    private var readings: [LessonItem] {
        var seen: Set<String> = []
        return session.scoredSteps.compactMap { model.catalog[$0.itemID] }.filter { seen.insert($0.arabic).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            FlowLayout(spacing: 20) {
                ForEach(readings) { item in
                    LetterView(text: item.arabic, ink: .inkOnMark, mark: .white)
                        .frame(width: item.isFragment ? 92 : 170, height: 96)
                }
            }
            Spacer(minLength: 0)
            Text(verbatim: "\(session.summary.firstTry) of \(session.scoredSteps.count)")
                .font(.system(size: 76, weight: .semibold))
                .minimumScaleFactor(0.6)
            Text(verbatim: "right away")
                .font(.title2)
                .padding(.bottom, 28)
            VStack(spacing: 8) {
                LessonPill(title: "Next set", action: again)
                LessonPill(title: "Done", isFilled: false, action: close)
            }
            .padding(.horizontal, -8)
        }
        .foregroundStyle(Color.inkOnMark)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
