import AVFoundation
import HarakatCore
import HarakatShared
import Observation
import QuartzCore
import SwiftUI
import UniformTypeIdentifiers

struct LabStep: Equatable {
    let id: String
    let label: String
    let pattern: HapticPattern
    var duration: Double

    init(id: String, label: String, pattern: HapticPattern, duration: Double? = nil) {
        self.id = id
        self.label = label
        self.pattern = pattern
        self.duration = min(max(duration ?? pattern.duration, 0.25), HapticLimits.previewSeconds)
    }
}

@Observable
final class LabModel {
    struct Run: Equatable {
        let id: String
        let startedAt: Double
    }

    var captured: HapticPattern?
    var versionA = HapticRecipe(name: "Pencil", pattern: FactoryRecipes["pencil"]?.pattern ?? HapticPattern([.tap(0.3, 0.9)]))
    var versionB = HapticRecipe(name: "Cushion", pattern: FactoryRecipes["cushion"]?.pattern ?? HapticPattern([.tap(0.5, 0.1)]))
    private(set) var run: Run?
    private(set) var isSequencing = false
    private(set) var message: String?
    let frames = FrameMonitor()

    @ObservationIgnored private let haptics: HapticController
    @ObservationIgnored private var sequence: Task<Void, Never>?

    static let pause = 0.45

    init(haptics: HapticController) { self.haptics = haptics }

    var isBusy: Bool { isSequencing || haptics.playback != nil }

    static func now() -> Double { ProcessInfo.processInfo.systemUptime }

    func elapsed(_ id: String) -> Double? {
        guard let run, run.id == id else { return nil }
        return Self.now() - run.startedAt
    }

    func play(_ steps: LabStep...) { perform(steps) }

    func perform(_ steps: [LabStep], pause: Double = LabModel.pause) {
        stop()
        guard !steps.isEmpty else { return }
        isSequencing = true
        sequence = Task {
            for (index, step) in steps.enumerated() {
                if index > 0 {
                    try? await Task.sleep(for: .seconds(pause))
                    guard !Task.isCancelled else { return }
                }
                let result = await haptics.play(step.pattern, label: step.label)
                guard !Task.isCancelled else { return }
                message = Self.explain(result)
                run = Run(id: step.id, startedAt: Self.now())
                try? await Task.sleep(for: .seconds(step.duration))
                guard !Task.isCancelled else { return }
                run = nil
            }
            isSequencing = false
        }
    }

    func stop() {
        sequence?.cancel()
        sequence = nil
        run = nil
        isSequencing = false
        haptics.stop()
    }

    static func explain(_ result: HapticController.Result) -> String? {
        switch result {
        case .played, .superseded, .duplicate: nil
        case .silent: "That one is silent on purpose."
        case .disabled: "App haptics are off. Turn them on in Settings, Haptics."
        case .unsupported: "This device can’t play haptics. You can still see, edit and export patterns."
        case .failed(let reason): "That didn’t play. \(reason)"
        }
    }
}

@Observable
final class FrameMonitor: NSObject {
    private(set) var isRunning = false
    private(set) var missed = 0
    private(set) var seen = 0

    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private var previous: CFTimeInterval?

    func start() {
        guard link == nil else { return }
        missed = 0
        seen = 0
        previous = nil
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.add(to: .main, forMode: .common)
        self.link = link
        isRunning = true
    }

    func stop() {
        link?.invalidate()
        link = nil
        isRunning = false
    }

    @objc private func tick(_ link: CADisplayLink) {
        defer { previous = link.timestamp }
        guard let previous else { return }
        let expected = max(link.targetTimestamp - link.timestamp, 0.001)
        let late = Int(((link.timestamp - previous) / expected).rounded()) - 1
        seen += 1
        if late > 0 { missed += late }
    }
}

enum AudioRoute {
    static var names: String {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        return outputs.isEmpty ? "None" : outputs.map(\.portName).joined(separator: ", ")
    }

    static var isWireless: Bool {
        let wireless: Set<AVAudioSession.Port> = [.bluetoothA2DP, .bluetoothLE, .bluetoothHFP, .airPlay, .carAudio]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { wireless.contains($0.portType) }
    }
}

extension UTType {
    nonisolated static let ahap = UTType(filenameExtension: "ahap", conformingTo: .json) ?? .json
}

nonisolated struct HapticDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.ahap, .json]
    static let writableContentTypes: [UTType] = [.ahap]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct LabScreen: ViewModifier {
    @Environment(AppModel.self) private var model
    let title: String

    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    if let message = model.lab.message {
                        Text(verbatim: message).font(.footnote).foregroundStyle(.secondary)
                    }
                    if model.lab.frames.isRunning {
                        Text("Missed frames, estimated: \(model.lab.frames.missed) of \(model.lab.frames.seen)")
                            .font(.footnote.monospacedDigit())
                    }
                    Button("Stop", systemImage: "stop.fill") { model.stopSensoryOutput() }
                        .buttonStyle(StopButtonStyle(isBusy: model.lab.isBusy))
                        .disabled(!model.lab.isBusy)
                }
                .padding(.horizontal, Space.margin)
                .padding(.vertical, 8)
                .readableWidth()
            }
            .scrollContentBackground(.hidden)
            .background(Color.ground.ignoresSafeArea())
            .onDisappear { model.lab.stop() }
    }
}

/// Always on screen, so it stays solid over the page and only takes colour while something plays.
private struct StopButtonStyle: ButtonStyle {
    let isBusy: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .foregroundStyle(isBusy ? AnyShapeStyle(Color.inkOnMark) : AnyShapeStyle(.secondary))
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(isBusy ? Color.mark : .surface, in: .capsule)
            .overlay { Capsule().strokeBorder(Color.ink.opacity(isBusy ? 0 : 0.1)) }
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.change, value: isBusy)
    }
}

extension View {
    func labScreen(_ title: String) -> some View { modifier(LabScreen(title: title)) }
}

struct LevelSlider: View {
    let title: String
    let low: String
    let high: String
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var unit = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(verbatim: shown).monospacedDigit().foregroundStyle(.secondary)
            }
            .font(.subheadline)
            .accessibilityHidden(true)
            Slider(value: rounded, in: range) {
                Text(title)
            } minimumValueLabel: {
                Text(low).font(.caption)
            } maximumValueLabel: {
                Text(high).font(.caption)
            }
            .accessibilityValue(Text(verbatim: shown))
        }
    }

    private var rounded: Binding<Double> {
        let step = unit.isEmpty ? 0.01 : 10
        return Binding { value } set: { value = min(max(($0 / step).rounded() * step, range.lowerBound), range.upperBound) }
    }

    private var shown: String {
        unit.isEmpty ? value.formatted(.number.precision(.fractionLength(2))) : "\(Int(value.rounded())) \(unit)"
    }
}

struct PatternShape: View {
    let pattern: HapticPattern
    var span: Double?
    var playhead: Double?

    var body: some View {
        Canvas { context, size in
            let span = max(self.span ?? pattern.duration, 0.1)
            let floor = size.height - 1
            var baseline = Path()
            baseline.move(to: CGPoint(x: 0, y: floor))
            baseline.addLine(to: CGPoint(x: size.width, y: floor))
            context.stroke(baseline, with: .color(.secondary.opacity(0.4)), lineWidth: 1)

            for event in pattern.audible.events {
                let start = event.time / span * size.width
                switch event.kind {
                case .tap:
                    let level = pattern.requestedLevel(at: event.time)
                    let top = floor - max(2, level.intensity * (size.height - 6))
                    var stem = Path()
                    stem.move(to: CGPoint(x: start + 1.5, y: floor))
                    stem.addLine(to: CGPoint(x: start + 1.5, y: top))
                    context.stroke(stem, with: .color(shade(level.sharpness)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                case .sustained:
                    let width = max(2, event.duration / span * size.width)
                    var column = 0.0
                    while column < width {
                        let level = pattern.requestedLevel(at: event.time + column / size.width * span)
                        let height = level.intensity * (size.height - 6)
                        let bar = CGRect(x: start + column, y: floor - height, width: min(2, width - column), height: height)
                        context.fill(Path(bar), with: .color(shade(level.sharpness)))
                        column += 2
                    }
                case .tone:
                    var line = Path()
                    line.move(to: CGPoint(x: start, y: 3))
                    line.addLine(to: CGPoint(x: start + event.duration / span * size.width, y: 3))
                    context.stroke(line, with: .color(.primary), style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                }
            }
            if let playhead, playhead <= span {
                var line = Path()
                line.move(to: CGPoint(x: playhead / span * size.width, y: 0))
                line.addLine(to: CGPoint(x: playhead / span * size.width, y: size.height))
                context.stroke(line, with: .color(.primary), lineWidth: 1.5)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Shape of the pattern")
        .accessibilityValue(Text(verbatim: summary))
    }

    private func shade(_ sharpness: Double) -> Color { .mark.opacity(0.35 + 0.65 * sharpness) }

    private var summary: String {
        let strongest = pattern.audible.events.map(\.intensity).max() ?? 0
        let length = pattern.duration.formatted(.number.precision(.fractionLength(2)))
        return "\(pattern.audible.events.count) events over \(length) seconds, strongest \(strongest.formatted(.number.precision(.fractionLength(2))))"
    }
}
