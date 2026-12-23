import HarakatCore
import SwiftUI

struct PronunciationView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section {
                NavigationLink("How the sounds are written") { RomanisationKeyView() }
                NavigationLink("Letter chart") { LetterChartView() }
                NavigationLink("Listening practice") { ListeningView() }
                Button("Record yourself", systemImage: "mic") { model.sheet = .recorder }
            }
            Section("Four forms to compare") {
                lensRow("Short or held vowel", "سَ", "sa", "سَا", "sā")
                lensRow("Single or held consonant", "سَ", "sa", "سَّ", "ssa")
                lensRow("Which part is held?", "سَا", "sā", "سَّ", "ssa")
                lensRow("In a real word", "دَرَسَ", "darasa", "دَرَّسَ", "darrasa", "he studied", "he taught")
            }
        }
        .navigationTitle("Pronunciation")
    }

    private func lensRow(
        _ title: String, _ a: String, _ aSound: String, _ b: String, _ bSound: String,
        _ aMeaning: String? = nil, _ bMeaning: String? = nil
    ) -> some View {
        Button {
            model.sheet = .lens(
                Reading(arabic: a, romanised: aSound, meaning: aMeaning),
                Reading(arabic: b, romanised: bSound, meaning: bMeaning)
            )
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(verbatim: "\(aSound) and \(bSound)").font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                ArabicText(a, size: 26)
                ArabicText(b, size: 26)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

struct RomanisationKeyView: View {
    var body: some View {
        List {
            Section {
                ForEach(Romanisation.key) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: entry.symbol).font(.title3)
                        Text(verbatim: entry.meaning).foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("These letters are a stepping stone. The Arabic is what you’re learning to read.")
            }
            Section("At the end of a word") {
                Text("Lessons show the full marked reading, with the last short vowel. When speakers pause, they usually drop it, so al-baytu is heard as al-bayt.")
            }
        }
        .navigationTitle("How sounds are written")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LetterChartView: View {
    var body: some View {
        List {
            Section {
                Text("After al-, sun letters are held and the l goes quiet. Moon letters leave the l clear.")
            } footer: {
                Text(verbatim: LetterChart.alifNote)
            }
            letters("Sun letters", .sun)
            letters("Moon letters", .moon)
        }
        .navigationTitle("Letter chart")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func letters(_ title: String, _ family: ArabicLetter.Family) -> some View {
        Section(title) {
            ForEach(LetterChart.letters.filter { $0.family == family }) { letter in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: letter.name)
                        Text(verbatim: letter.sound).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 12)
                    ArabicText(letter.character, size: 32)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct ListeningView: View {
    @Environment(AppModel.self) private var model
    @State private var index = 0
    @State private var showsTranscript = false

    var body: some View {
        let words = model.catalog.items.filter { !$0.isFragment && $0.kind == .read }
        if words.indices.contains(index) {
            let item = words[index]
            ScrollView {
                VStack(spacing: Space.section) {
                    if showsTranscript || !isVoiceReady {
                        ArabicText(item.arabic, size: 60, relativeTo: .largeTitle)
                        Text(verbatim: item.romanised).font(.title2)
                        Text(verbatim: item.meaning ?? "").foregroundStyle(.secondary)
                        TimingStrip(segments: item.reading.bars)
                    }
                    controls(item)
                    HStack(spacing: Space.related) {
                        Button("Previous") { move(-1, words.count) }.disabled(index == 0)
                        Button("Next word") { move(1, words.count) }.disabled(index == words.count - 1)
                    }
                    .buttonStyle(QuietButtonStyle())
                }
                .padding(Space.margin)
                .readableWidth()
            }
            .navigationTitle("Listening")
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear { model.voice.stop() }
        }
    }

    private var isVoiceReady: Bool { model.preferences.usesDeviceVoice && model.voice.arabicVoice != nil }

    @ViewBuilder
    private func controls(_ item: LessonItem) -> some View {
        if isVoiceReady {
            VStack(spacing: Space.related) {
                Button(playTitle, systemImage: playSymbol) {
                    if model.voice.status == .idle {
                        model.voice.speak(item.arabic, rate: model.preferences.speechRate)
                    } else {
                        model.voice.togglePause()
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                Button(showsTranscript ? "Hide the word" : "Show the word") { showsTranscript.toggle() }
                    .buttonStyle(QuietButtonStyle())
                LabeledContent("Speed") { SpeechRateSlider() }
                Text("This is your iPhone’s built-in voice, not a recording of a person. It hasn’t been checked by a teacher.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } else {
            Text(model.voice.arabicVoice == nil
                ? "There are no recordings yet, and this iPhone has no Arabic voice. You can add one in iPhone Settings, Accessibility, Read & Speak, Voices."
                : "There are no recordings yet. You can turn on your iPhone’s built-in Arabic voice in Harakat’s settings.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if model.voice.arabicVoice != nil {
                Button("Open settings") { model.sheet = .settings }.buttonStyle(QuietButtonStyle())
            }
        }
    }

    private var playTitle: String {
        switch model.voice.status {
        case .idle: "Play"
        case .speaking: "Pause"
        case .paused: "Continue"
        }
    }

    private var playSymbol: String {
        if case .speaking = model.voice.status { "pause.fill" } else { "play.fill" }
    }

    private func move(_ step: Int, _ count: Int) {
        model.voice.stop()
        index = min(max(0, index + step), count - 1)
        showsTranscript = false
    }
}

struct SpeechRateSlider: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Slider(
            value: Binding { model.preferences.speechRate } set: { rate in
                model.updatePreferences { $0.speechRate = rate }
            },
            in: 0.2...0.6, step: 0.05
        ) {
            Text("Speed")
        } minimumValueLabel: {
            Image(systemName: "tortoise").accessibilityLabel("Slower")
        } maximumValueLabel: {
            Image(systemName: "hare").accessibilityLabel("Faster")
        }
    }
}
