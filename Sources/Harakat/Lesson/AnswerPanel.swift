import HarakatCore
import HarakatShared
import SwiftUI

/// What the learner asked for after answering. The letter on screen follows it.
enum Aside: Equatable {
    case why
    case example(String)
}

struct AnswerPanel: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem
    let shown: LessonItem
    let aside: Aside?
    let wasRevealed: Bool
    let player: SoundPlayer
    let follow: (Aside?) -> Void
    let next: () -> Void
    @AccessibilityFocusState.Binding var focus: LetterLessonView.Focus?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) { names }
                VStack(alignment: .leading, spacing: 0) { names }
            }
            .contentTransition(.opacity)
            .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: explanation)
                .font(.title3)
                .contentTransition(.opacity)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            chips.padding(.vertical, 14)
            SoundStrip(
                segments: shown.reading.segments, pattern: model.rhythm(for: shown.reading),
                label: shown.romanised, player: player
            )
            .padding(.bottom, 12)
            Pill(title: continueTitle, isOnMark: true, action: next)
                .padding(.horizontal, -8)
                .accessibilityFocused($focus, equals: .next)
        }
        .foregroundStyle(Color.inkOnMark)
        .padding(.horizontal, 8)
        .layoutPriority(1)
    }

    @ViewBuilder
    private var names: some View {
        Text(verbatim: shown.romanised)
            .display(60)
            .lineLimit(1)
            .minimumScaleFactor(0.4)
        if let meaning = shown.meaning {
            Text(verbatim: meaning).font(.title3).lineLimit(1)
        }
    }

    private var explanation: String {
        if aside == .why || (wasRevealed && aside == nil) { return shown.why }
        return shown.praise
    }

    private var continueTitle: String {
        guard let session = model.session else { return "Continue" }
        let next = session.steps.dropFirst(session.currentIndex + 1).first
        guard let next else { return "See how it went" }
        if next.kind == .recheck { return "Try an earlier one again" }
        return model.catalog[next.itemID]?.leadIn ?? "Continue"
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                if case .example = aside {
                    chip("Back to \(item.romanised)", "arrow.uturn.backward") { follow(nil) }
                }
                if let contrast = shown.contrast {
                    chip("Compare", "arrow.left.arrow.right") { model.sheet = .lens(shown.reading, contrast) }
                }
                if model.canSpeak(shown) {
                    chip("Hear it", "speaker.wave.2") {
                        model.voice.speak(shown.arabic, rate: model.preferences.speechRate)
                    }
                    .accessibilityHint("Uses the iPhone’s Arabic voice")
                }
                if aside == nil {
                    ForEach(model.engine.followUps(for: item.id)) { followUp in
                        if followUp != .why || !wasRevealed {
                            chip(followUp.rawValue, nil) { ask(followUp) }
                        }
                    }
                }
                if aside == .why { chip("Close", "xmark") { follow(nil) } }
            }
            .padding(.horizontal, 8)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -8)
    }

    private func chip(_ title: String, _ symbol: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.footnote.weight(.semibold)) }
                Text(verbatim: title)
            }
            .font(.callout.weight(.semibold))
            .padding(.horizontal, 16)
            .frame(minHeight: Space.hitTarget)
            .background(.white.opacity(0.32), in: .capsule)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(verbatim: title))
    }

    private func ask(_ followUp: SessionEngine.FollowUp) {
        model.answer(followUp, for: item.id)
        switch followUp {
        case .why: follow(.why)
        case .another: follow(item.another.map(Aside.example))
        case .opposite: follow(item.opposite.map(Aside.example))
        }
    }
}
