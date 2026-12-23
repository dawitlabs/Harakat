import HarakatCore
import HarakatShared
import SwiftUI

struct ComposerView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var recipe: HapticRecipe
    @State private var saved: Snapshot
    @State private var document: ComposerDocument
    @State private var selection: UUID?
    @State private var zoom = 200.0
    @State private var snapsToGrid = true
    @State private var repeats = 1
    @State private var playsPart = false
    @State private var partStart = 0.0
    @State private var partEnd = 1000.0
    @State private var playingFrom = 0.0
    @State private var hasLoadedBeats = false
    private let isCopy: Bool

    private struct Snapshot: Equatable {
        let name: String
        let pattern: HapticPattern
        let beats: [Double]
    }

    init(recipe: HapticRecipe) {
        let own = recipe.isFactory ? recipe.duplicated() : recipe
        isCopy = recipe.isFactory
        _recipe = State(initialValue: own)
        _saved = State(initialValue: Snapshot(name: own.name, pattern: own.pattern, beats: []))
        _document = State(initialValue: ComposerDocument(pattern: own.pattern))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Name", text: $recipe.name).font(.title3.weight(.semibold)).submitLabel(.done)
                    Text(isCopy
                        ? "You’re editing a copy. The original stays as it was. Changes save when you leave."
                        : "Changes save when you leave.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                history
                ComposerTimeline(
                    document: $document, selection: $selection, zoom: $zoom, snapsToGrid: snapsToGrid, playingFrom: playingFrom
                )
                adding
                if let event = document.event(selection) {
                    EventInspector(event: event, document: $document, selection: $selection)
                } else {
                    Text("Tap an event to change it. Drag it to move it.").font(.subheadline).foregroundStyle(.secondary)
                }
                DisclosureGroup("Change over time") {
                    EnvelopeEditor(curves: curves, duration: max(document.pattern.duration, 0.1)).padding(.top, 12)
                }
                playback
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen("Composer")
        .onAppear(perform: loadBeats)
        .onDisappear(perform: save)
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { save() }
        }
    }

    private var history: some View {
        HStack(spacing: 4) {
            IconButton(title: "Undo", symbol: "arrow.uturn.backward") { document.undo() }.disabled(!document.canUndo)
            IconButton(title: "Redo", symbol: "arrow.uturn.forward") { document.redo() }.disabled(!document.canRedo)
            Spacer()
            IconButton(title: "Zoom out", symbol: "minus.magnifyingglass") { zoom = max(ComposerTimeline.zoomRange.lowerBound, zoom / 1.5) }
            IconButton(title: "Zoom in", symbol: "plus.magnifyingglass") { zoom = min(ComposerTimeline.zoomRange.upperBound, zoom * 1.5) }
        }
    }

    private var adding: some View {
        FlowLayout {
            Button("Add tap") { selection = document.add(.tap, at: nextStart) }
            Button("Add hold") { selection = document.add(.sustained, at: nextStart) }
            Button("Add tone") { selection = document.add(.tone, at: nextStart) }
            Button("Line up to 10 ms") { document.quantise() }
        }
        .buttonStyle(ChipButtonStyle())
    }

    private var nextStart: Double {
        document.pattern.events.isEmpty ? 0 : min(document.pattern.duration + 0.1, HapticLimits.previewSeconds - 0.2)
    }

    private var playback: some View {
        VStack(alignment: .leading, spacing: 16) {
            Toggle("Snap to 10 ms while dragging", isOn: $snapsToGrid)
            Stepper("Play \(repeats) \(repeats == 1 ? "time" : "times")", value: $repeats, in: 1...HapticLimits.maximumRepeats)
            Toggle("Play only part of it", isOn: $playsPart)
            if playsPart {
                let end = max(50, document.pattern.duration * 1000)
                LevelSlider(title: "From", low: "0", high: "End", value: $partStart, range: 0...end, unit: "ms")
                LevelSlider(title: "To", low: "0", high: "End", value: $partEnd, range: 0...end, unit: "ms")
            }
            if let problem = document.pattern.problems.first {
                Text(verbatim: problem).font(.subheadline)
            }
            Button("Play", action: play)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(!document.pattern.problems.isEmpty)
            Text("The drawing is the shape you’re asking for. The app can’t sense the motor. Previews stop after ten seconds.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var curves: Binding<[HapticCurve]> {
        Binding { document.pattern.curves } set: { next in
            for parameter in [HapticCurve.Parameter.intensityMultiplier, .sharpnessOffset] {
                document.setCurve(parameter, points: next.first { $0.parameter == parameter }?.points ?? [])
            }
        }
    }

    private func play() {
        let whole = document.pattern
        let range = min(partStart, partEnd) / 1000...max(partStart, partEnd) / 1000
        playingFrom = playsPart ? range.lowerBound : 0
        let part = playsPart ? whole.selecting(range) : whole
        let step = LabStep(id: "composer", label: recipe.name, pattern: part)
        model.lab.perform(Array(repeating: step, count: repeats), pause: 0.2)
    }

    private func loadBeats() {
        guard !hasLoadedBeats else { return }
        hasLoadedBeats = true
        let beats = model.state.recipeBeats[recipe.id] ?? []
        document = ComposerDocument(pattern: recipe.pattern, beats: beats)
        saved = Snapshot(name: recipe.name, pattern: recipe.pattern, beats: beats)
    }

    private func save() {
        let trimmed = recipe.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let current = Snapshot(name: trimmed.isEmpty ? saved.name : trimmed, pattern: document.pattern, beats: document.beats)
        guard current != saved, !current.pattern.events.isEmpty else { return }
        recipe.name = current.name
        recipe.pattern = current.pattern
        model.saveRecipe(recipe, beats: current.beats)
        saved = current
    }
}

struct ComposerTimeline: View {
    @Environment(AppModel.self) private var model
    @Binding var document: ComposerDocument
    @Binding var selection: UUID?
    @Binding var zoom: Double
    let snapsToGrid: Bool
    let playingFrom: Double
    @State private var drag: (id: UUID, seconds: Double, isTrim: Bool)?
    @GestureState private var pinch = 1.0

    static let zoomRange = 60.0...900.0
    private static let laneHeight: CGFloat = 48
    private static let kinds: [HapticEvent.Kind] = [.tap, .sustained, .tone]

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(["Taps", "Holds", "Tones", "Beats"], id: \.self) { name in
                    Text(name).font(.caption).foregroundStyle(.secondary).frame(height: Self.laneHeight)
                }
                Text("Shape").font(.caption).foregroundStyle(.secondary).frame(height: 64)
            }
            .accessibilityHidden(true)
            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Self.kinds, id: \.self) { kind in lane(kind) }
                        beatLane
                        PatternShape(pattern: document.pattern, span: span).frame(width: width, height: 64)
                    }
                    playhead
                }
                .frame(width: width, alignment: .leading)
            }
            .simultaneousGesture(
                MagnifyGesture().updating($pinch) { value, pinch, _ in pinch = value.magnification }
                    .onEnded { value in zoom = clamped(zoom * value.magnification) }
            )
        }
    }

    private var scale: Double { clamped(zoom * pinch) }
    private var span: Double { min(HapticLimits.previewSeconds, max(1, document.pattern.duration + 0.5)) }
    private var width: Double { span * scale }

    private func clamped(_ value: Double) -> Double { min(Self.zoomRange.upperBound, max(Self.zoomRange.lowerBound, value)) }

    private func lane(_ kind: HapticEvent.Kind) -> some View {
        ZStack(alignment: .topLeading) {
            grid
            ForEach(document.pattern.events.filter { $0.kind == kind }) { event in block(event) }
        }
        .frame(width: width, height: Self.laneHeight, alignment: .topLeading)
        .contentShape(.rect)
        .onTapGesture { selection = nil }
    }

    private var grid: some View {
        Canvas { context, size in
            var second = 0.0
            while second <= span {
                var line = Path()
                line.move(to: CGPoint(x: second * scale, y: 0))
                line.addLine(to: CGPoint(x: second * scale, y: size.height))
                let isWhole = second.truncatingRemainder(dividingBy: 1) == 0
                context.stroke(line, with: .color(.secondary.opacity(isWhole ? 0.4 : 0.15)), lineWidth: 1)
                second += 0.25
            }
        }
        .frame(width: width, height: Self.laneHeight)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityHidden(true)
    }

    private func block(_ event: HapticEvent) -> some View {
        let isSelected = event.id == selection
        let shift = drag?.id == event.id ? drag : nil
        let start = max(0, event.time + (shift?.isTrim == false ? shift?.seconds ?? 0 : 0))
        let length = max(0.01, event.duration + (shift?.isTrim == true ? shift?.seconds ?? 0 : 0))
        let size = event.kind == .tap ? 14 : max(14, length * scale)
        return ZStack(alignment: .trailing) {
            RoundedRectangle(cornerRadius: 7)
                .fill((event.kind == .tap ? Color.ink : .mark).opacity(event.isMuted ? 0.2 : 0.4 + 0.6 * event.intensity))
                .overlay {
                    if isSelected { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.ink, lineWidth: 2) }
                }
                .frame(width: size, height: 30)
            if isSelected, event.kind != .tap {
                Capsule().fill(.primary).frame(width: 4, height: 18).padding(.trailing, 4)
                    .frame(width: 28, height: Self.laneHeight, alignment: .trailing)
                    .contentShape(.rect)
                    .highPriorityGesture(dragging(event, isTrim: true))
            }
        }
        .frame(minWidth: Space.hitTarget, minHeight: Self.laneHeight, alignment: .leading)
        .contentShape(.rect)
        .onTapGesture { selection = event.id }
        .highPriorityGesture(dragging(event, isTrim: false))
        .offset(x: start * scale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken(event)))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { selection = event.id }
        .accessibilityAdjustableAction { direction in
            document.move(event.id, to: event.time + (direction == .increment ? HapticLimits.gridSeconds : -HapticLimits.gridSeconds))
        }
    }

    private func dragging(_ event: HapticEvent, isTrim: Bool) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global)
            .onChanged { value in
                selection = event.id
                drag = (event.id, snapped(value.translation.width / scale), isTrim)
            }
            .onEnded { value in
                let seconds = snapped(value.translation.width / scale)
                if isTrim {
                    document.trim(event.id, to: event.duration + seconds)
                } else {
                    document.move(event.id, to: event.time + seconds)
                }
                drag = nil
            }
    }

    private func snapped(_ seconds: Double) -> Double {
        snapsToGrid ? (seconds / HapticLimits.gridSeconds).rounded() * HapticLimits.gridSeconds : seconds
    }

    private var beatLane: some View {
        ZStack(alignment: .topLeading) {
            grid
            ForEach(document.beats, id: \.self) { beat in
                Image(systemName: "diamond.fill")
                    .foregroundStyle(Color.harakatAccent)
                    .frame(width: 20, height: Self.laneHeight)
                    .offset(x: beat * scale - 10)
            }
        }
        .frame(width: width, height: Self.laneHeight, alignment: .topLeading)
        .contentShape(.rect)
        .onTapGesture { location in document.toggleBeat(at: location.x / scale) }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Visual beats, \(document.beats.count)"))
        .accessibilityHint("Adds or removes a beat at the selected event")
        .accessibilityAction { document.toggleBeat(at: document.event(selection)?.time ?? 0) }
    }

    private var playhead: some View {
        TimelineView(.animation(paused: model.lab.run?.id != "composer")) { _ in
            if let elapsed = model.lab.elapsed("composer") {
                let position = playingFrom + elapsed
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(.primary).frame(width: 2, height: Self.laneHeight * 4 + 64).offset(x: position * scale)
                    ForEach(document.beats.filter { (0..<0.12).contains(position - $0) }, id: \.self) { beat in
                        Circle().fill(.primary).frame(width: 22, height: 22)
                            .offset(x: beat * scale - 11, y: Self.laneHeight * 3 + 13)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func spoken(_ event: HapticEvent) -> String {
        let kind = switch event.kind {
        case .tap: "Tap"
        case .sustained: "Hold"
        case .tone: "Tone"
        }
        let level = event.intensity.formatted(.number.precision(.fractionLength(2)))
        return "\(kind) at \(Int((event.time * 1000).rounded())) milliseconds, strength \(level)\(event.isMuted ? ", muted" : "")"
    }
}

struct EventInspector: View {
    let event: HapticEvent
    @Binding var document: ComposerDocument
    @Binding var selection: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                number("Start", \.time)
                if event.kind != .tap { number("Length", \.duration) }
            }
            LevelSlider(title: event.kind == .tone ? "Volume" : "Strength", low: "Silent", high: "Full", value: binding(\.intensity))
            LevelSlider(
                title: event.kind == .tone ? "Pitch" : "Texture", low: event.kind == .tone ? "Low" : "Round",
                high: event.kind == .tone ? "High" : "Crisp", value: binding(\.sharpness)
            )
            if event.kind != .tap {
                DisclosureGroup("Edges") {
                    EdgeControls(event: Binding { document.event(event.id) ?? event } set: { document.update($0) })
                        .padding(.top, 12)
                }
            }
            HStack {
                IconButton(title: "Duplicate", symbol: "plus.square.on.square") { selection = document.duplicate(event.id) }
                IconButton(title: event.isMuted ? "Unmute" : "Mute", symbol: event.isMuted ? "speaker.slash.fill" : "speaker.slash") {
                    document.toggleMute(event.id)
                }
                IconButton(title: "Delete", symbol: "trash") {
                    document.delete(event.id)
                    selection = nil
                }
                Spacer()
                Button("Done") { selection = nil }.frame(minHeight: Space.hitTarget)
            }
        }
        .padding(16)
        .background(Color.surface, in: .rect(cornerRadius: 28, style: .continuous))
    }

    private func binding(_ path: WritableKeyPath<HapticEvent, Double>) -> Binding<Double> {
        Binding { (document.event(event.id) ?? event)[keyPath: path] } set: { value in
            var next = document.event(event.id) ?? event
            next[keyPath: path] = value
            document.update(next)
        }
    }

    private func number(_ title: String, _ path: WritableKeyPath<HapticEvent, Double>) -> some View {
        let seconds = binding(path)
        return LabeledContent(title) {
            HStack(spacing: 4) {
                TextField(
                    title, value: Binding { seconds.wrappedValue * 1000 } set: { seconds.wrappedValue = $0 / 1000 },
                    format: .number.precision(.fractionLength(0))
                )
                .textFieldStyle(.roundedBorder)
                .keyboardType(.numberPad)
                .monospacedDigit()
                Text("ms").foregroundStyle(.secondary)
            }
        }
    }
}
