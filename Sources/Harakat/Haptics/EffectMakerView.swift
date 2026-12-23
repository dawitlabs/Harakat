import HarakatCore
import SwiftUI

struct EffectMakerView: View {
    @Environment(AppModel.self) private var model
    @State private var event = HapticEvent.sustained(for: 0.3, 0.6, 0.5)
    @State private var curves: [HapticCurve] = []
    @State private var repeats = 1
    @State private var spacing = 200.0
    @State private var name = ""
    @State private var isNaming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                TimelineView(.animation(paused: model.lab.run?.id != "effect")) { _ in
                    PatternShape(pattern: pattern, playhead: model.lab.elapsed("effect")).frame(height: 90)
                }
                Text("This is the shape you’re asking for. The app can’t sense the motor.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Picker("Type", selection: $event.kind) {
                    Text("Tap").tag(HapticEvent.Kind.tap)
                    Text("Hold").tag(HapticEvent.Kind.sustained)
                }
                .pickerStyle(.segmented)
                LevelSlider(title: "Strength", low: "Silent", high: "Full", value: $event.intensity)
                LevelSlider(title: "Texture", low: "Round", high: "Crisp", value: $event.sharpness)
                LevelSlider(title: "Starts after", low: "0", high: "1 s", value: milliseconds(\.time), range: 0...1000, unit: "ms")
                if event.kind == .sustained {
                    LevelSlider(title: "Length", low: "Short", high: "3 s", value: milliseconds(\.duration), range: 50...3000, unit: "ms")
                    DisclosureGroup("Edges") { EdgeControls(event: $event).padding(.top, 12) }
                    DisclosureGroup("Change over time") {
                        EnvelopeEditor(curves: $curves, duration: event.duration).padding(.top, 12)
                    }
                }
                Stepper("Play \(repeats) \(repeats == 1 ? "time" : "times")", value: $repeats, in: 1...HapticLimits.maximumRepeats)
                if repeats > 1 {
                    LevelSlider(title: "Space between", low: "0", high: "1 s", value: $spacing, range: 0...1000, unit: "ms")
                }
                Button("Play") { model.lab.play(LabStep(id: "effect", label: "Effect maker", pattern: pattern)) }
                    .buttonStyle(PrimaryButtonStyle())
                HStack(spacing: Space.related) {
                    Button("Save recipe") { isNaming = true }
                    NavigationLink("Open in composer") {
                        ComposerView(recipe: HapticRecipe(name: "My effect", pattern: pattern))
                    }
                }
                .buttonStyle(QuietButtonStyle())
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen("Effect maker")
        .alert("Save recipe", isPresented: $isNaming) {
            TextField("Name", text: $name)
            Button("Save") {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                model.saveRecipe(HapticRecipe(name: trimmed.isEmpty ? "My effect" : trimmed, pattern: pattern))
                name = ""
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var pattern: HapticPattern {
        var event = event
        if event.kind == .tap { event.duration = 0 } else { event.duration = max(0.05, event.duration) }
        let shifted = curves.map { HapticCurve($0.parameter, at: event.time, points: $0.points) }
        return HapticPattern([event], curves: event.kind == .tap ? [] : shifted)
            .repeated(repeats, gap: spacing / 1000)
    }

    private func milliseconds(_ path: WritableKeyPath<HapticEvent, Double>) -> Binding<Double> {
        Binding { event[keyPath: path] * 1000 } set: { event[keyPath: path] = $0 / 1000 }
    }
}

struct EdgeControls: View {
    @Binding var event: HapticEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LevelSlider(title: "Attack", low: "Sudden", high: "Gradual", value: $event.attack)
            LevelSlider(title: "Decay", low: "Sudden", high: "Gradual", value: $event.decay)
            LevelSlider(title: "Release", low: "Sudden", high: "Gradual", value: $event.release)
            Toggle("Keep its strength until the end", isOn: $event.sustains)
            Text("iOS treats these as amounts from 0 to 1, not as times.").font(.footnote).foregroundStyle(.secondary)
        }
    }
}

struct EnvelopeEditor: View {
    @Binding var curves: [HapticCurve]
    let duration: Double
    @State private var parameter = HapticCurve.Parameter.intensityMultiplier
    @State private var dragged: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.related) {
            Picker("Curve", selection: $parameter) {
                Text("Strength").tag(HapticCurve.Parameter.intensityMultiplier)
                Text("Texture").tag(HapticCurve.Parameter.sharpnessOffset)
            }
            .pickerStyle(.segmented)
            graph.frame(height: 160)
            Text(parameter == .intensityMultiplier
                ? "Multiplies the strength you set. 1 leaves it alone and 0 silences it."
                : "Adds to the texture you set. 0 leaves it alone.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                HStack {
                    numberField("Time in milliseconds", value: point.time * 1000) { move(index, to: .init($0 / 1000, point.value)) }
                    Text("ms").foregroundStyle(.secondary)
                    numberField("Value", value: point.value) { move(index, to: .init(point.time, $0)) }
                    IconButton(title: "Delete point \(index + 1)", symbol: "minus.circle") {
                        write(points.enumerated().filter { $0.offset != index }.map(\.element))
                    }
                }
            }
            HStack {
                Button("Add point") {
                    let last = points.last
                    write(points + [.init(min(duration, (last?.time ?? -0.1) + 0.1), last?.value ?? parameter.neutral)])
                }
                .disabled(points.count >= HapticLimits.pointsPerCurve)
                Spacer()
                Button("Clear curve") { write([]) }.disabled(points.isEmpty)
            }
            .frame(minHeight: Space.hitTarget)
        }
    }

    private var points: [HapticCurve.Point] { curves.first { $0.parameter == parameter }?.points ?? [] }

    private var graph: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Color(uiColor: .secondarySystemBackground))
                Path { path in
                    path.addLines(points.map { place($0, in: size) })
                }
                .stroke(Color.harakatAccent, lineWidth: 2)
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    Circle()
                        .fill(Color.harakatAccent)
                        .frame(width: dragged == index ? 26 : 16)
                        .frame(width: Space.hitTarget, height: Space.hitTarget)
                        .contentShape(.circle)
                        .position(place(point, in: size))
                        .highPriorityGesture(
                            DragGesture(minimumDistance: 2, coordinateSpace: .named("envelope"))
                                .onChanged { value in
                                    dragged = index
                                    move(index, to: read(value.location, in: size))
                                }
                                .onEnded { _ in dragged = nil }
                        )
                }
            }
            .coordinateSpace(.named("envelope"))
        }
        .accessibilityHidden(true)
    }

    private func place(_ point: HapticCurve.Point, in size: CGSize) -> CGPoint {
        let range = parameter.range
        let height = (point.value - range.lowerBound) / (range.upperBound - range.lowerBound)
        return CGPoint(x: min(1, point.time / max(duration, 0.01)) * size.width, y: (1 - height) * size.height)
    }

    private func read(_ location: CGPoint, in size: CGSize) -> HapticCurve.Point {
        let range = parameter.range
        let height = 1 - location.y / max(size.height, 1)
        return .init(location.x / max(size.width, 1) * duration, range.lowerBound + height * (range.upperBound - range.lowerBound))
    }

    private func move(_ index: Int, to point: HapticCurve.Point) {
        var next = points
        guard next.indices.contains(index), point.time.isFinite, point.value.isFinite else { return }
        let earliest = index > 0 ? next[index - 1].time : 0
        let latest = index < next.count - 1 ? next[index + 1].time : duration
        next[index] = .init(
            min(max(point.time, earliest), max(earliest, latest)),
            min(max(point.value, parameter.range.lowerBound), parameter.range.upperBound)
        )
        write(next)
    }

    private func write(_ points: [HapticCurve.Point]) {
        let others = curves.filter { $0.parameter != parameter }
        curves = points.isEmpty ? others : others + [HapticCurve(parameter, points: points)]
    }

    private func numberField(_ title: String, value: Double, _ change: @escaping (Double) -> Void) -> some View {
        TextField(title, value: Binding { value } set: { change($0) }, format: .number.precision(.fractionLength(0...2)))
            .textFieldStyle(.roundedBorder)
            .keyboardType(.numbersAndPunctuation)
            .monospacedDigit()
            .accessibilityLabel(title)
    }
}
