import HarakatCore
import HarakatShared
import SwiftUI

@Observable
final class SoundPlayer {
    private(set) var played = 0.0
    private(set) var active: Int?
    private(set) var isScrubbing = false

    @ObservationIgnored private let haptics: HapticController
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var heldAt = Date.distantPast

    private static let restart = 0.5

    init(haptics: HapticController) { self.haptics = haptics }

    func play(_ segments: [SoundSegment], pattern: HapticPattern, label: String, after delay: Double = 0) {
        rewind()
        task = Task {
            if delay > 0 {
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
            }
            await haptics.play(pattern, label: label)
            guard !Task.isCancelled else { return }
            var end = 0.0
            for segment in segments {
                let length = Double(segment.illustrativeMilliseconds)
                end += length
                withAnimation(.press) { active = segment.id }
                withAnimation(.linear(duration: length / 1000)) { played = end }
                try? await Task.sleep(for: .seconds(length / 1000))
                guard !Task.isCancelled else { return }
            }
            withAnimation(.press) { active = nil }
        }
    }

    func scrub(to time: Double, segments: [SoundSegment], pattern: HapticPattern) {
        let total = SoundRhythm.duration(of: segments) * 1000
        let place = min(max(time, 0), total)
        let segment = SoundRhythm.activeSegment(at: min(place, total - 1) / 1000, in: segments)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { played = place }
        guard let segment, pattern.events.indices.contains(segment) else { return }
        let event = pattern.events[segment]
        if !isScrubbing {
            task?.cancel()
            isScrubbing = true
            hold(event)
        } else if haptics.playback == nil, Date.now.timeIntervalSince(heldAt) > Self.restart {
            hold(event)
        } else {
            haptics.updateHold(intensity: event.intensity, sharpness: event.sharpness)
        }
        if active != segment { withAnimation(.press) { active = segment } }
    }

    private func hold(_ event: HapticEvent) {
        heldAt = .now
        task = Task { await haptics.beginHold(intensity: event.intensity, sharpness: event.sharpness) }
    }

    func endScrub() {
        guard isScrubbing else { return }
        isScrubbing = false
        task?.cancel()
        haptics.stop()
        withAnimation(.press) { active = nil }
    }

    func reset() {
        rewind()
        haptics.stop()
    }

    private func rewind() {
        task?.cancel()
        task = nil
        isScrubbing = false
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            played = 0
            active = nil
        }
    }
}

struct SoundStrip: View {
    let segments: [SoundSegment]
    let pattern: HapticPattern
    let label: String
    let player: SoundPlayer
    var span = 0.0
    var height: CGFloat = 96
    var ink = Color.inkOnMark
    var vowel = Color.white
    @State private var began: Date?

    private static let fullWidth = 520.0
    private static let gap: CGFloat = 6
    private static let tap = 0.18
    @ScaledMetric(relativeTo: .headline) private var labelHeight: CGFloat = 34

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / max(Self.fullWidth, span, total)
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .leading) {
                    bars(scale).opacity(0.3)
                    bars(scale).mask(alignment: .leading) {
                        Rectangle().frame(width: max(0, player.played * scale))
                    }
                }
                .frame(height: height)
                HStack(spacing: 0) {
                    ForEach(segments) { segment in
                        Text(verbatim: segment.isHeld && segment.role == .consonant ? segment.sound + segment.sound : segment.sound)
                            .font(.headline)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .frame(width: width(segment, scale))
                            .padding(.trailing, Self.gap)
                    }
                }
            }
            .contentShape(.rect)
            .gesture(drag(scale))
        }
        .frame(height: height + labelHeight)
        .foregroundStyle(ink)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: segments.map(\.spokenDescription).joined(separator: ", ")))
        .accessibilityHint("Plays the rhythm")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { play() }
    }

    private var total: Double { SoundRhythm.duration(of: segments) * 1000 }

    private func width(_ segment: SoundSegment, _ scale: Double) -> CGFloat {
        max(2, Double(segment.illustrativeMilliseconds) * scale - Self.gap)
    }

    private func bars(_ scale: Double) -> some View {
        HStack(spacing: 0) {
            ForEach(segments) { segment in
                Group {
                    switch segment.role {
                    case .consonant: TickShape().fill(ink)
                    case .vowel: RoundedRectangle(cornerRadius: min(28, height * 0.3), style: .continuous).fill(vowel)
                    }
                }
                .frame(width: width(segment, scale))
                .padding(.trailing, Self.gap)
            }
        }
    }

    private func drag(_ scale: Double) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if began == nil { began = value.time }
                let hasMoved = abs(value.translation.width) > 6
                let isHeld = value.time.timeIntervalSince(began ?? value.time) > Self.tap
                guard hasMoved || isHeld || player.isScrubbing else { return }
                player.scrub(to: value.location.x / scale, segments: segments, pattern: pattern)
            }
            .onEnded { _ in
                began = nil
                if player.isScrubbing { player.endScrub() } else { play() }
            }
    }

    private func play() { player.play(segments, pattern: pattern, label: label) }
}

nonisolated struct TickShape: Shape {
    func path(in rect: CGRect) -> Path {
        let width: CGFloat = 5
        let count = max(1, Int((rect.width + 4) / 9))
        let step = count > 1 ? (rect.width - width) / CGFloat(count - 1) : 0
        var path = Path()
        for index in 0..<count {
            let tick = CGRect(x: rect.minX + CGFloat(index) * step, y: rect.minY, width: width, height: rect.height)
            path.addRoundedRect(in: tick, cornerSize: CGSize(width: 2.5, height: 2.5))
        }
        return path
    }
}
