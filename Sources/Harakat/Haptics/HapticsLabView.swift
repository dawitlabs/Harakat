import HarakatCore
import SwiftUI

struct HapticsLabView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: HapticRecipe?
    @State private var showsDiagnostics = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.section) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(support.text, systemImage: support.symbol).font(.subheadline.weight(.medium))
                    Text("Strength is what Harakat asks for. Zero is silent and full is the most iOS allows. What you feel also depends on this iPhone and its settings.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: Space.related) {
                    Text("Touch pad").font(.title3.weight(.semibold))
                    Text("Tap for one hit. Hold and move to feel it change. A hold ends after three seconds.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    TouchPad()
                    TouchPadControls()
                    if let captured = model.lab.captured { capturedView(captured) }
                }
                links("Feel", [
                    .init("Strength ladder", "Silent to full, in seven steps", "chart.bar.fill") { LadderView(kind: .strength) },
                    .init("Texture ladder", "Round to crisp, at one strength", "circle.lefthalf.filled") { LadderView(kind: .texture) },
                    .init("Compare A and B", "With the labels hidden, if you like", "a.circle") { CompareView() },
                    .init("iOS effects", "The ones built into every app", "iphone") { SystemPaletteView() },
                ])
                links("Make", [
                    .init("Effect maker", "One effect, with every setting", "slider.horizontal.3") { EffectMakerView() },
                    .init("Composer", "Arrange taps, holds, tones and beats", "timeline.selection") {
                        ComposerView(recipe: HapticRecipe(name: "New pattern", pattern: HapticPattern([.tap(0.6, 0.5)])))
                    },
                    .init("Recipes", "Twelve to start with, plus your own", "square.stack") { RecipeLibraryView() },
                ])
                links("Use", [
                    .init("Arabic rhythm", "Feel a held vowel and a held consonant", "waveform") { FourFormsView() },
                    .init("Lesson haptics", "Choose what each answer feels like", "book") { LessonHapticsView() },
                    .init("Sound and timing", "Check that sound, touch and light agree", "metronome") { SyncTestView() },
                    .init("Moving a mark", "A spring you can tune", "arrow.up.and.down") { SpringDemoView() },
                ])
                notes
                Button("Diagnostics", systemImage: "stethoscope") { showsDiagnostics = true }
                    .frame(minHeight: Space.hitTarget)
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen("Haptics Lab")
        .navigationDestination(item: $editing) { ComposerView(recipe: $0) }
        .sheet(isPresented: $showsDiagnostics) { DiagnosticsView() }
    }

    private var support: (text: String, symbol: String) {
        if model.haptics.state == .unsupported { return ("This device can’t play haptics", "iphone.slash") }
        if !model.preferences.hapticsEnabled { return ("App haptics are off", "hand.raised.slash") }
        return ("This device can play haptics", "checkmark")
    }

    private func capturedView(_ pattern: HapticPattern) -> some View {
        VStack(alignment: .leading, spacing: Space.related) {
            Text("Your last touch").font(.headline)
            PatternShape(pattern: pattern).frame(height: 56)
            FlowLayout {
                Button("Play") { model.lab.play(LabStep(id: "captured", label: "Your last touch", pattern: pattern)) }
                Button("Save as A") { model.lab.versionA = HapticRecipe(name: "Touch A", pattern: pattern) }
                Button("Save as B") { model.lab.versionB = HapticRecipe(name: "Touch B", pattern: pattern) }
                Button("Edit") { editing = HapticRecipe(name: "My touch", pattern: pattern) }
                Button("Use in Sound Lens") {
                    let recipe = HapticRecipe(name: "My touch", pattern: pattern)
                    model.saveRecipe(recipe)
                    model.updatePreferences { $0.soundLensRecipe = recipe.id }
                }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            if SoundRhythm.Texture(pattern) == nil {
                Text("This touch is silent, so Sound Lens would keep its usual feel.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var notes: some View {
        if !model.state.hapticNotes.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("What you noticed").font(.title3.weight(.semibold))
                    Spacer()
                    Button("Clear") { model.updateState { $0.hapticNotes = [] } }.frame(minHeight: Space.hitTarget)
                }
                ForEach(model.state.hapticNotes.suffix(6).reversed()) { note in
                    LabeledContent(note.subject, value: note.answer).font(.subheadline)
                }
            }
        }
    }

    private struct Row: Identifiable {
        let title: String
        let detail: String
        let symbol: String
        let destination: AnyView
        var id: String { title }

        init(_ title: String, _ detail: String, _ symbol: String, @ViewBuilder destination: () -> some View) {
            self.title = title
            self.detail = detail
            self.symbol = symbol
            self.destination = AnyView(destination())
        }
    }

    private func links(_ title: String, _ rows: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.title3.weight(.semibold))
            ForEach(rows) { row in
                NavigationLink { row.destination } label: {
                    HStack(spacing: 14) {
                        Image(systemName: row.symbol).foregroundStyle(Color.harakatAccent).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                            Text(row.detail).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.forward").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .frame(minHeight: Space.choiceHeight)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
    }
}

struct LadderView: View {
    enum Kind { case strength, texture }

    @Environment(AppModel.self) private var model
    let kind: Kind

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(kind == .strength
                    ? "A silent step, then six taps from faint to full. Texture stays the same."
                    : "Five taps at one strength, from round to crisp.")
                Button("Play all") {
                    model.lab.play(LabStep(id: "ladder", label: title, pattern: ladder.pattern, duration: ladder.duration))
                }
                .buttonStyle(PrimaryButtonStyle())
                TimelineView(.animation(paused: model.lab.run?.id != "ladder")) { _ in
                    let active = model.lab.elapsed("ladder").flatMap { ladder.activeStep(at: $0) }
                    VStack(spacing: 8) {
                        ForEach(ladder.steps) { step in row(step, isActive: step.id == active) }
                    }
                }
                Text(kind == .strength
                    ? "Which is the first one you can feel? Tap its circle to note it."
                    : "Which feels roundest, and which feels crispest? Tap its circle to note it.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen(title)
    }

    private var ladder: HapticLadder { kind == .strength ? .strength : .texture }
    private var title: String { kind == .strength ? "Strength ladder" : "Texture ladder" }

    private func level(_ step: HapticLadder.Step) -> String {
        let value = kind == .strength ? step.intensity : step.sharpness
        return step.isSilent ? "Silent" : value.formatted(.number.precision(.fractionLength(2)))
    }

    private func row(_ step: HapticLadder.Step, isActive: Bool) -> some View {
        HStack(spacing: Space.related) {
            Button { model.lab.play(LabStep(id: "step\(step.id)", label: level(step), pattern: step.pattern)) } label: {
                HStack {
                    Text(verbatim: level(step)).monospacedDigit().frame(width: 60, alignment: .leading)
                    Capsule()
                        .fill(isActive ? Color.primary : Color.harakatAccent.opacity(kind == .strength ? 1 : 0.35 + 0.65 * step.sharpness))
                        .frame(width: max(4, 160 * (kind == .strength ? step.intensity : 0.65)), height: 10)
                    Spacer(minLength: 0)
                    if isActive { Image(systemName: "hand.tap.fill") }
                }
                .frame(minHeight: Space.hitTarget)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "Play \(level(step))"))
            noteControl(step)
        }
    }

    @ViewBuilder
    private func noteControl(_ step: HapticLadder.Step) -> some View {
        switch kind {
        case .strength:
            IconButton(title: "First one I feel is \(level(step))", symbol: isNoted("First felt", step) ? "checkmark.circle.fill" : "circle") {
                model.noteHaptic("First felt", level(step))
            }
        case .texture:
            Menu {
                Button("Roundest") { model.noteHaptic("Roundest", level(step)) }
                Button("Crispest") { model.noteHaptic("Crispest", level(step)) }
            } label: {
                Image(systemName: isNoted("Roundest", step) || isNoted("Crispest", step) ? "checkmark.circle.fill" : "circle")
                    .frame(minWidth: Space.hitTarget, minHeight: Space.hitTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: "Note \(level(step))"))
        }
    }

    private func isNoted(_ subject: String, _ step: HapticLadder.Step) -> Bool {
        model.state.hapticNotes.last { $0.subject == subject }?.answer == level(step)
    }
}

struct SystemPaletteView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                ForEach(SystemFeedback.allCases) { effect in
                    Button { if model.haptics.canPlay { effect.play() } } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(effect.title)
                                Text(effect.detail).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "play").foregroundStyle(Color.harakatAccent)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .disabled(!model.haptics.canPlay)
                }
            } footer: {
                Text("iOS decides how these feel. Soft and rigid are materials, not steps on a strength scale. They’re too short to stop.")
            }
        }
        .navigationTitle("iOS effects")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CompareView: View {
    @Environment(AppModel.self) private var model
    @State private var isBlind = false
    @State private var trial = CompareView.newTrial()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Toggle("Hide which is which", isOn: $isBlind)
                    .onChange(of: isBlind) { _, _ in restart() }
                if isBlind { blind } else { open }
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen("Compare A and B")
    }

    @ViewBuilder
    private var open: some View {
        @Bindable var lab = model.lab
        version("A", $lab.versionA)
        version("B", $lab.versionB)
        Button("Play A, then B") {
            lab.play(step("A", lab.versionA), step("B", lab.versionB))
        }
        .buttonStyle(PrimaryButtonStyle())
    }

    private func version(_ name: String, _ recipe: Binding<HapticRecipe>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(verbatim: "\(name). \(recipe.wrappedValue.name)").font(.headline)
                Spacer()
                Menu("Change") {
                    ForEach(model.state.recipes + FactoryRecipes.all) { option in
                        Button(option.name) { recipe.wrappedValue = option }
                    }
                }
                .frame(minHeight: Space.hitTarget)
            }
            TimelineView(.animation(paused: model.lab.run?.id != name)) { _ in
                PatternShape(
                    pattern: recipe.wrappedValue.pattern,
                    span: max(model.lab.versionA.pattern.duration, model.lab.versionB.pattern.duration),
                    playhead: model.lab.elapsed(name)
                )
                .frame(height: 64)
            }
            Button("Play \(name)", systemImage: "play") { model.lab.play(step(name, recipe.wrappedValue)) }
                .buttonStyle(QuietButtonStyle())
        }
    }

    @ViewBuilder
    private var blind: some View {
        Text("The two are in a random order. Play them, then choose.")
        HStack(spacing: Space.related) {
            Button("Play first", systemImage: "play") { play([0]) }
            Button("Play second", systemImage: "play") { play([1]) }
        }
        .buttonStyle(QuietButtonStyle())
        Button("Play both") { play([0, 1]) }.buttonStyle(PrimaryButtonStyle())
        if let preferred = trial.preferred {
            let winner = recipe(preferred)
            Text(verbatim: "You chose \(preferred.rawValue), \(winner.name).").font(.title3)
            PatternShape(pattern: winner.pattern).frame(height: 64)
            Button("Try again in a new order", action: restart).buttonStyle(QuietButtonStyle())
        } else {
            HStack(spacing: Space.related) {
                Button("I prefer the first") { vote(0) }
                Button("I prefer the second") { vote(1) }
            }
            .buttonStyle(QuietButtonStyle())
        }
    }

    private func recipe(_ version: BlindTrial.Version) -> HapticRecipe {
        version == .a ? model.lab.versionA : model.lab.versionB
    }

    private func step(_ id: String, _ recipe: HapticRecipe) -> LabStep {
        LabStep(id: id, label: recipe.name, pattern: recipe.pattern)
    }

    private func play(_ positions: [Int]) {
        model.lab.perform(positions.map { step("blind\($0)", recipe(trial.order[$0])) })
    }

    private func vote(_ position: Int) {
        trial.choose(position)
        if let preferred = trial.preferred { model.noteHaptic("Hidden A and B", "Preferred \(recipe(preferred).name)") }
    }

    private func restart() {
        model.lab.stop()
        trial = Self.newTrial()
    }

    private static func newTrial() -> BlindTrial {
        var generator = SystemRandomNumberGenerator()
        return BlindTrial(using: &generator)
    }
}

struct FourFormsView: View {
    @Environment(AppModel.self) private var model

    private static let forms = [
        Reading(arabic: "سَ", romanised: "sa", meaning: "Both short"),
        Reading(arabic: "سَا", romanised: "sā", meaning: "Vowel held"),
        Reading(arabic: "سَّ", romanised: "ssa", meaning: "Consonant held"),
        Reading(arabic: "سَّا", romanised: "ssā", meaning: "Both held"),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Crisp is the consonant. Round is the vowel. The timing is a teaching sketch, not a recording.")
                ForEach(Self.forms) { form in row(form) }
                Button("Play all four") { model.lab.perform(Self.forms.map(step)) }.buttonStyle(PrimaryButtonStyle())
                Picker("Strength", selection: style) {
                    Text("Subtle").tag(SoundRhythm.Style.subtle)
                    Text("Standard").tag(SoundRhythm.Style.standard)
                    Text("Expressive").tag(SoundRhythm.Style.expressive)
                }
                .pickerStyle(.segmented)
                .disabled(chosen != nil)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Consonant feel")
                        Text(verbatim: chosen?.name ?? "Built in").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Menu("Change") {
                        Button("Built in") { choose(nil) }
                        ForEach(usable) { recipe in Button(recipe.name) { choose(recipe.id) } }
                    }
                    .frame(minHeight: Space.hitTarget)
                }
                Text("Sound Lens uses these same choices.").font(.footnote).foregroundStyle(.secondary)
            }
            .padding(Space.margin)
            .readableWidth()
        }
        .labScreen("Arabic rhythm")
    }

    private var chosen: HapticRecipe? { model.preferences.soundLensRecipe.flatMap(model.state.recipe) }
    private var usable: [HapticRecipe] {
        (model.state.recipes + FactoryRecipes.all).filter { SoundRhythm.Texture($0.pattern) != nil }
    }

    private var style: Binding<SoundRhythm.Style> {
        Binding { model.preferences.rhythmStyle } set: { style in model.updatePreferences { $0.rhythmStyle = style } }
    }

    private func choose(_ id: String?) { model.updatePreferences { $0.soundLensRecipe = id } }

    private func step(_ form: Reading) -> LabStep {
        LabStep(
            id: form.arabic, label: form.romanised, pattern: model.rhythm(for: form),
            duration: SoundRhythm.duration(of: form.segments)
        )
    }

    private func row(_ form: Reading) -> some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "\(form.romanised)   \(form.meaning ?? "")").font(.subheadline)
                TimelineView(.animation(paused: model.lab.run?.id != form.arabic)) { _ in
                    TimingStrip(
                        segments: form.bars,
                        activeID: model.lab.elapsed(form.arabic).flatMap { SoundRhythm.activeSegment(at: $0, in: form.segments) }
                    )
                }
            }
            Spacer(minLength: 8)
            ArabicText(form.arabic, size: 40)
            IconButton(title: "Play \(form.romanised)", symbol: "play") { model.lab.play(step(form)) }
        }
    }
}

struct LessonHapticsView: View {
    @Environment(AppModel.self) private var model
    @State private var draft = LessonHaptics()

    var body: some View {
        List {
            Section {
                Picker("Level", selection: $draft.level) {
                    ForEach(LessonHapticLevel.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("Try things here first. Lessons don’t change until you apply them.")
            }
            Section("What each moment feels like") {
                ForEach(LessonAction.allCases) { action in row(action) }
            }
            .disabled(draft.level == .off)
            Section {
                Button("Apply to lessons") { model.updatePreferences { $0.lessonHaptics = draft } }
                    .disabled(draft == model.preferences.lessonHaptics)
                Button("Go back to the standard set") { draft.overrides = [:] }.disabled(draft.overrides.isEmpty)
            }
        }
        .labScreen("Lesson haptics")
        .onAppear { draft = model.preferences.lessonHaptics }
    }

    private func row(_ action: LessonAction) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(action.title)
                Text(verbatim: assignment(action)).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Menu("Change") {
                Button("Standard") { draft.overrides[action] = nil }
                Button("Silent") { draft.overrides[action] = LessonHaptics.silentOverride }
                ForEach(model.state.recipes + FactoryRecipes.all) { recipe in
                    Button(recipe.name) { draft.overrides[action] = recipe.id }
                }
            }
            .buttonStyle(.borderless)
            IconButton(title: "Play \(action.title)", symbol: "play") {
                guard let pattern = draft.pattern(for: action, recipe: model.state.recipe) else { return }
                model.lab.play(LabStep(id: action.rawValue, label: action.title, pattern: pattern))
            }
        }
    }

    private func assignment(_ action: LessonAction) -> String {
        guard let override = draft.overrides[action] else { return "Standard" }
        if override == LessonHaptics.silentOverride { return "Silent" }
        return model.state.recipe(override)?.name ?? "Standard"
    }
}

struct DiagnosticsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let report = model.haptics.diagnostics
        SheetStack {
            List {
                Section {
                    LabeledContent("Engine", value: engine)
                    LabeledContent("Audio route", value: AudioRoute.names)
                    LabeledContent("Events asked for", value: "\(report.requestedEvents)")
                    LabeledContent("First start", value: milliseconds(report.coldStart))
                    LabeledContent("Later start", value: milliseconds(report.warmStart))
                    LabeledContent("Last scheduling", value: milliseconds(report.lastScheduling))
                    LabeledContent("Engine resets", value: "\(report.resets)")
                } footer: {
                    Text("Scheduling is how long the software took. The motor adds its own delay, which an app can’t measure.")
                }
                Section {
                    Toggle("Count missed frames", isOn: Binding { model.lab.frames.isRunning } set: { isOn in
                        isOn ? model.lab.frames.start() : model.lab.frames.stop()
                    })
                } footer: {
                    Text("An estimate, shown at the bottom of each lab screen. It stops when you leave the app.")
                }
                Section("Recent engine messages") {
                    if report.errors.isEmpty { Text("None").foregroundStyle(.secondary) }
                    ForEach(Array(report.errors.enumerated()), id: \.offset) { Text(verbatim: $0.element) }
                }
            }
            .navigationTitle("Diagnostics")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var engine: String {
        switch model.haptics.state {
        case .unsupported: "Not on this device"
        case .idle: "Idle"
        case .starting: "Starting"
        case .ready: "Ready"
        case .failed: "Stopped by a problem"
        }
    }

    private func milliseconds(_ seconds: Double?) -> String {
        seconds.map { "\(($0 * 1000).formatted(.number.precision(.fractionLength(1)))) ms" } ?? "Not measured"
    }
}
