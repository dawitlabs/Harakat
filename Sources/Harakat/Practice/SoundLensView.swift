import HarakatCore
import SwiftUI

struct SoundLensView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let first: Reading
    let second: Reading
    var hidesFirstSound = false
    @State private var selected = 0
    @State private var run: Run?
    @State private var task: Task<Void, Never>?

    struct Run: Equatable {
        let side: Int
        let startedAt: Date
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.section) {
                    side(0)
                    side(1)
                    if !hidesFirstSound { Text(verbatim: difference).font(.body) }
                    Picker("Reading", selection: $selected) {
                        Text(verbatim: "A  \(hidesFirstSound ? "your question" : first.romanised)").tag(0)
                        Text(verbatim: "B  \(second.romanised)").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityAdjustableAction { direction in
                        selected = direction == .increment ? 1 : 0
                    }
                    transport
                    Text("Bars show a teaching rhythm, not a recording. Longer bars are held longer.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(Space.margin)
                .readableWidth()
            }
            .navigationTitle("Compare")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .onChange(of: selected) { _, _ in
            if run == nil { model.play(.comparisonChanged) }
        }
        .onDisappear(perform: stop)
    }

    private func reading(_ side: Int) -> Reading { side == 0 ? first : second }

    private func side(_ index: Int) -> some View {
        let reading = reading(index)
        let isHidden = hidesFirstSound && index == 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(index == 0 ? "A" : "B").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                    Text(verbatim: isHidden ? "Your question" : reading.romanised).font(.title2)
                    if let meaning = reading.meaning, !isHidden {
                        Text(verbatim: meaning).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 16)
                ArabicText(reading.arabic, size: 64, relativeTo: .largeTitle)
                    .opacity(selected == index ? 1 : 0.4)
            }
            if !isHidden {
                TimelineView(.animation(paused: run?.side != index)) { timeline in
                    TimingStrip(segments: reading.bars, activeID: activeSegment(index, at: timeline.date))
                }
            }
        }
        .springs(on: selected)
        .contentShape(.rect)
        .onTapGesture { selected = index }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected == index ? .isSelected : [])
    }

    private func activeSegment(_ index: Int, at date: Date) -> Int? {
        guard let run, run.side == index else { return nil }
        return SoundRhythm.activeSegment(at: date.timeIntervalSince(run.startedAt), in: reading(index).segments)
    }

    private var transport: some View {
        VStack(alignment: .leading, spacing: Space.related) {
            HStack(spacing: Space.related) {
                Button("Play A", systemImage: "play") { play([0]) }.buttonStyle(QuietButtonStyle())
                Button("Play B", systemImage: "play") { play([1]) }.buttonStyle(QuietButtonStyle())
            }
            if run == nil {
                Button("Play both", systemImage: "play.fill") { play([0, 1]) }.buttonStyle(PrimaryButtonStyle())
            } else {
                Button("Stop", systemImage: "stop.fill", action: stop).buttonStyle(PrimaryButtonStyle())
            }
            if model.haptics.canPlay {
                Label("Feel the difference. Sharp is the consonant, round is the vowel.", systemImage: "hand.tap")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var difference: String {
        let left = first.segments
        let right = second.segments
        guard left.map(\.role) == right.map(\.role) else { return "The two readings have different sounds." }
        let changes = zip(left, right).filter { $0.isHeld != $1.isHeld }.map { $0.isHeld ? ($0, "A") : ($1, "B") }
        guard !changes.isEmpty else {
            return "Both take the same time. Only the vowels change."
        }
        let sentences = changes.map { segment, name in
            "\(name) holds the \(segment.role == .vowel ? "vowel" : "consonant") \(segment.sound)."
        }
        guard changes.count == 1, let only = changes.first else { return sentences.joined(separator: " ") }
        let rest = only.0.role == .vowel ? "The consonant stays the same." : "The vowel after it doesn’t get longer."
        return "\(sentences[0]) \(rest)"
    }

    private func play(_ sides: [Int]) {
        stop()
        task = Task {
            for side in sides {
                selected = side
                let reading = reading(side)
                await model.haptics.play(model.rhythm(for: reading), label: reading.romanised)
                guard !Task.isCancelled else { return }
                run = Run(side: side, startedAt: .now)
                try? await Task.sleep(for: .seconds(SoundRhythm.duration(of: reading.segments)))
                guard !Task.isCancelled else { return }
                run = nil
                try? await Task.sleep(for: .milliseconds(450))
                guard !Task.isCancelled else { return }
            }
        }
    }

    private func stop() {
        task?.cancel()
        task = nil
        run = nil
        model.haptics.stop()
    }
}
