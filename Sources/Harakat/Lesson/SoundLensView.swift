import HarakatCore
import HarakatShared
import SwiftUI

/// Two readings, one above the other, at the same size and the same time scale.
struct SoundLensView: View {
    @Environment(AppModel.self) private var model
    let first: Reading
    let second: Reading
    var hidesFirstSound = false

    var body: some View {
        Lens(first: first, second: second, hidesFirstSound: hidesFirstSound, haptics: model.haptics)
    }
}

private struct Lens: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let first: Reading
    let second: Reading
    let hidesFirstSound: Bool
    @State private var top: SoundPlayer
    @State private var bottom: SoundPlayer
    @State private var task: Task<Void, Never>?

    private static let pause = 0.45

    init(first: Reading, second: Reading, hidesFirstSound: Bool, haptics: HapticController) {
        self.first = first
        self.second = second
        self.hidesFirstSound = hidesFirstSound
        _top = State(initialValue: SoundPlayer(haptics: haptics))
        _bottom = State(initialValue: SoundPlayer(haptics: haptics))
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView { halves }.background(Color.mark)
            } else {
                halves
            }
        }
        .overlay(alignment: .topTrailing) {
            Button("Close", systemImage: "xmark") { dismiss() }
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ink)
                .frame(width: 52, height: 52)
                .buttonStyle(PressStyle())
                .padding(8)
        }
        .presentationDetents([.large])
        .onDisappear(perform: stop)
    }

    private var halves: some View {
        VStack(spacing: 0) {
            half(first, player: top, ink: .ink, mark: .mark, isHidden: hidesFirstSound)
                .padding(.top, 44)
                .background(Color.ground)
            VStack(alignment: .leading, spacing: 0) {
                half(second, player: bottom, ink: .inkOnMark, mark: .white, isHidden: false)
                Group {
                    if !hidesFirstSound { Text(verbatim: difference).font(.body.weight(.medium)).padding(.bottom, 14) }
                    Pill(title: "Play both", isOnMark: true, action: playBoth).padding(.horizontal, -8)
                    Text("The bars show a teaching rhythm, not a recording.")
                        .font(.footnote)
                        .padding(.top, 10)
                }
                .padding(.horizontal, 24)
            }
            .foregroundStyle(Color.inkOnMark)
            .padding(.bottom, 12)
            .background(Color.mark, ignoresSafeAreaEdges: .bottom)
        }
    }

    private func half(_ reading: Reading, player: SoundPlayer, ink: Color, mark: Color, isHidden: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: isHidden ? "Your letter" : reading.romanised)
                        .display(isHidden ? 30 : 46)
                        .lineLimit(1)
                        .minimumScaleFactor(0.45)
                    if let meaning = reading.meaning, !isHidden { Text(verbatim: meaning).font(.body) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                LetterView(
                    text: reading.arabic, neighbours: [first.arabic, second.arabic], ink: ink, mark: mark,
                    active: reduceMotion || Arabic.clusters(in: reading.arabic).count > 2 ? nil : role(reading, player)
                )
                .frame(maxWidth: .infinity)
                .frame(minHeight: 110, maxHeight: typeSize.isAccessibilitySize ? 160 : .infinity)
                .onTapGesture { play(reading, player) }
            }
            if !isHidden {
                SoundStrip(
                    segments: reading.segments, pattern: model.rhythm(for: reading), label: reading.romanised,
                    player: player, span: span, height: 68, ink: ink, vowel: mark
                )
            }
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
        .frame(maxHeight: .infinity)
    }

    private var span: Double {
        max(SoundRhythm.duration(of: first.segments), SoundRhythm.duration(of: second.segments)) * 1000
    }

    private func role(_ reading: Reading, _ player: SoundPlayer) -> SoundSegment.Role? {
        guard let active = player.active else { return nil }
        return reading.segments.first { $0.id == active }?.role
    }

    private var difference: String {
        let left = first.segments
        let right = second.segments
        guard left.map(\.role) == right.map(\.role) else { return "The two readings have different sounds." }
        let changes = zip(left, right).filter { $0.isHeld != $1.isHeld }
        guard !changes.isEmpty else { return "Both take the same time. Only the vowels change." }
        let sentences = changes.map { one, other in
            let held = one.isHeld ? one : other
            let name = one.isHeld ? first.romanised : second.romanised
            return "\(name) holds the \(held.role == .vowel ? "vowel" : "consonant") \(held.sound)."
        }
        guard changes.count == 1, let only = changes.first else { return sentences.joined(separator: " ") }
        let rest = only.0.role == .vowel ? "The consonant stays the same." : "The vowel after it doesn’t get longer."
        return "\(sentences[0]) \(rest)"
    }

    private func play(_ reading: Reading, _ player: SoundPlayer) {
        stop()
        player.play(reading.segments, pattern: model.rhythm(for: reading), label: reading.romanised)
    }

    private func playBoth() {
        stop()
        let sides: [(Reading, SoundPlayer)] = hidesFirstSound ? [(second, bottom)] : [(first, top), (second, bottom)]
        task = Task {
            for (reading, player) in sides {
                player.play(reading.segments, pattern: model.rhythm(for: reading), label: reading.romanised)
                try? await Task.sleep(for: .seconds(SoundRhythm.duration(of: reading.segments) + Self.pause))
                guard !Task.isCancelled else { return }
            }
        }
    }

    private func stop() {
        task?.cancel()
        task = nil
        top.reset()
        bottom.reset()
    }
}
