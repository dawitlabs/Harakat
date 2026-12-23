import HarakatCore
import SwiftUI

struct SyncTestView: View {
    enum Mode: String, CaseIterable, Identifiable {
        case all = "All", sound = "Sound", touch = "Touch", light = "Light"
        var id: String { rawValue }
    }

    @Environment(AppModel.self) private var model
    @State private var mode = Mode.all
    @State private var offset = 0.0

    private static let beats = [0.3, 0.9, 1.5, 2.1]
    private static let length = 2.6

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Four beats. Sound and touch are scheduled together on one timeline, and the light follows the same clock.")
                Picker("Play", selection: $mode) {
                    ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                TimelineView(.animation(paused: model.lab.run?.id != "sync")) { _ in
                    HStack(spacing: Space.related) {
                        ForEach(Self.beats, id: \.self) { beat in
                            Circle()
                                .fill(isLit(beat) ? Color.harakatAccent : Color(uiColor: .secondarySystemBackground))
                                .overlay { Circle().strokeBorder(.separator) }
                        }
                    }
                    .frame(height: 64)
                    .accessibilityHidden(true)
                }
                LevelSlider(title: "Move the sound", low: "Earlier", high: "Later", value: $offset, range: -200...200, unit: "ms")
                Button("Play") {
                    model.lab.play(LabStep(id: "sync", label: "Sound and timing", pattern: pattern, duration: Self.length))
                }
                .buttonStyle(PrimaryButtonStyle())
                Label(
                    AudioRoute.isWireless
                        ? "Playing through \(AudioRoute.names). Wireless sound arrives late, so it may not line up. Move the sound earlier to make up for it."
                        : "Playing through \(AudioRoute.names).",
                    systemImage: AudioRoute.isWireless ? "exclamationmark.triangle" : "speaker.wave.2"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen("Sound and timing")
    }

    private var pattern: HapticPattern {
        var events: [HapticEvent] = []
        if mode == .all || mode == .touch { events += Self.beats.map { .tap(at: $0, 0.7, 0.7) } }
        if mode == .all || mode == .sound {
            events += Self.beats.map {
                HapticEvent(kind: .tone, time: max(0, $0 + offset / 1000), duration: 0.08, intensity: 0.5, sharpness: 0.7)
            }
        }
        if events.isEmpty { events = [.tap(0, 0)] }
        return HapticPattern(events)
    }

    private func isLit(_ beat: Double) -> Bool {
        guard mode == .all || mode == .light, let elapsed = model.lab.elapsed("sync") else { return false }
        return (0..<0.12).contains(elapsed - beat)
    }
}

struct SpringDemoView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var response = 350.0
    @State private var damping = 0.7
    @State private var offset = SpringDemoView.start
    @State private var grabbed: CGSize?
    @State private var isPlaced = false

    private static let start = CGSize(width: 0, height: 130)
    private static let reach: CGFloat = 80

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(reduceMotion
                    ? "Reduce Motion is on, so the mark fades into place instead of springing."
                    : "Drag the mark up to the letter and let go. You can catch it while it moves.")
                stage
                Button(isPlaced ? "Take the mark off" : "Place the mark") { settle(placed: !isPlaced, velocity: 0) }
                    .buttonStyle(QuietButtonStyle())
                LevelSlider(title: "Response", low: "Quick", high: "Slow", value: $response, range: 100...900, unit: "ms")
                LevelSlider(title: "Damping", low: "Bouncy", high: "Still", value: $damping, range: 0.2...1)
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen("Moving a mark")
    }

    private var stage: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20).fill(Color(uiColor: .secondarySystemBackground))
            ArabicText(isPlaced ? "سَ" : "س", size: 110, relativeTo: .largeTitle)
                .contentTransition(.opacity)
                .foregroundStyle(isPlaced ? Color.harakatAccent : .primary)
                .offset(y: -40)
            Text(verbatim: Mark.fathah.dottedCirclePreview)
                .font(.system(size: 64))
                .frame(width: 90, height: 90)
                .contentShape(.rect)
                .opacity(isPlaced && grabbed == nil ? 0 : 1)
                .offset(offset)
                .highPriorityGesture(dragging)
                .accessibilityHidden(true)
        }
        .frame(height: 360)
        .clipShape(.rect(cornerRadius: 20))
    }

    private var dragging: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { value in
                let origin = grabbed ?? offset
                if grabbed == nil {
                    grabbed = origin
                    isPlaced = false
                }
                offset = CGSize(width: origin.width + value.translation.width, height: origin.height + value.translation.height)
            }
            .onEnded { value in
                let landing = CGSize(
                    width: offset.width + value.predictedEndTranslation.width - value.translation.width,
                    height: offset.height + value.predictedEndTranslation.height - value.translation.height
                )
                let isNear = min(distance(offset), distance(landing)) < Self.reach
                grabbed = nil
                settle(placed: isNear, velocity: value.velocity.height)
            }
    }

    private func distance(_ size: CGSize) -> CGFloat { hypot(size.width, size.height + 90) }

    private func settle(placed: Bool, velocity: CGFloat) {
        let target = placed ? CGSize(width: 0, height: -90) : Self.start
        let remaining = target.height - offset.height
        let relative = abs(remaining) > 1 ? velocity / remaining : 0
        let spring = Spring(response: response / 1000, dampingRatio: damping)
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .interpolatingSpring(spring, initialVelocity: relative)) {
            offset = target
            isPlaced = placed
        }
        if placed {
            model.lab.play(LabStep(id: "detent", label: "Mark placed", pattern: HapticPattern([.tap(0.6, 0.8)])))
        }
    }
}
