import HarakatCore
import HarakatShared
import SwiftUI

struct PronunciationView: View {
    @Environment(AppModel.self) private var model

    private struct Pair: Identifiable {
        let title: String
        let first: Reading
        let second: Reading
        var id: String { title }
    }

    private static let pairs = [
        Pair(
            title: "Short or held vowel",
            first: Reading(arabic: "سَ", romanised: "sa"), second: Reading(arabic: "سَا", romanised: "sā")
        ),
        Pair(
            title: "Single or held consonant",
            first: Reading(arabic: "سَ", romanised: "sa"), second: Reading(arabic: "سَّ", romanised: "ssa")
        ),
        Pair(
            title: "Which part is held?",
            first: Reading(arabic: "سَا", romanised: "sā"), second: Reading(arabic: "سَّ", romanised: "ssa")
        ),
        Pair(
            title: "In a real word",
            first: Reading(arabic: "دَرَسَ", romanised: "darasa", meaning: "he studied"),
            second: Reading(arabic: "دَرَّسَ", romanised: "darrasa", meaning: "he taught")
        ),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(Self.pairs) { pair in card(pair) }
                VStack(spacing: 8) {
                    link("Letter chart", "Sun and moon letters, with their sounds", "circle.lefthalf.filled") { LetterChartView() }
                    link("How sounds are written", "The marks above ā, ī and ū", "textformat.abc.dottedunderline") { RomanisationKeyView() }
                    link("Listening practice", "One word at a time", "headphones") { ListeningView() }
                    Button { model.sheet = .recorder } label: {
                        LinkLabel(title: "Record yourself", detail: "Hear which part you hold", symbol: "mic")
                    }
                    .buttonStyle(PressStyle())
                }
                .padding(.top, 8)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .readableWidth()
        }
        .background(Color.ground.ignoresSafeArea())
        .navigationTitle("Pronunciation")
    }

    private func card(_ pair: Pair) -> some View {
        Button { model.sheet = .lens(pair.first, pair.second) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 16) {
                    side(pair.first, pair)
                    side(pair.second, pair)
                }
                Text(verbatim: pair.title).font(.title3.weight(.semibold))
            }
            .foregroundStyle(Color.ink)
            .card()
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Compares \(pair.first.romanised) with \(pair.second.romanised)")
    }

    private func side(_ reading: Reading, _ pair: Pair) -> some View {
        VStack(spacing: 8) {
            LetterView(text: reading.arabic, neighbours: [pair.first.arabic, pair.second.arabic]).frame(height: 96)
            Text(verbatim: reading.romanised).font(.headline)
        }
        .frame(maxWidth: .infinity)
    }

    private func link(
        _ title: String, _ detail: String, _ symbol: String, @ViewBuilder to destination: () -> some View
    ) -> some View {
        NavigationLink(destination: destination) { LinkLabel(title: title, detail: detail, symbol: symbol) }
            .buttonStyle(PressStyle())
    }
}

struct LinkLabel: View {
    let title: String
    let detail: String
    let symbol: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: symbol).font(.title3).frame(width: 28).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title).font(.title3.weight(.semibold))
                Text(verbatim: detail).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ink)
        .card()
        .accessibilityElement(children: .combine)
    }
}

struct RomanisationKeyView: View {
    var body: some View {
        List {
            Section {
                ForEach(Romanisation.key) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: entry.symbol).font(.title.weight(.semibold))
                        Text(verbatim: entry.meaning).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            } footer: {
                Text("These letters are a stepping stone. The Arabic is what you’re learning to read.")
            }
            Section("At the end of a word") {
                Text("Lessons show the full marked reading, with the last short vowel. When speakers pause, they usually drop it, so al-baytu is heard as al-bayt.")
            }
        }
        .groundedList()
        .navigationTitle("How sounds are written")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Sun letters by day, moon letters by night.
struct LetterChartView: View {
    @State private var selected: ArabicLetter?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                family(.sun, "Sun letters", "After al-, the l goes quiet and the letter is held.", "الشَّمْسُ", "ash-shamsu")
                    .foregroundStyle(Color.inkOnMark)
                    .background { Color.mark.padding(.top, -900) }
                family(.moon, "Moon letters", "After al-, the l stays clear.", "الْقَمَرُ", "al-qamaru")
                    .foregroundStyle(.white)
                    .background { Color.night.padding(.bottom, -900) }
            }
        }
        .background(Color.night.ignoresSafeArea())
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selected) { LetterCard(letter: $0) }
    }

    private func family(
        _ family: ArabicLetter.Family, _ title: String, _ rule: String, _ word: String, _ sound: String
    ) -> some View {
        let isSun = family == .sun
        return VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: title).display(40).accessibilityAddTraits(.isHeader)
                Text(verbatim: rule).font(.title3)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 8)], spacing: 8) {
                ForEach(LetterChart.letters.filter { $0.family == family }) { letter in
                    Button { selected = letter } label: {
                        ArabicText(letter.character, size: 46, maxWidth: 60)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(Text(verbatim: "\(letter.name), \(letter.sound)"))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            HStack(spacing: 16) {
                Text(verbatim: sound).font(.title2.weight(.semibold))
                Spacer(minLength: 0)
                LetterView(text: word, ink: isSun ? .inkOnMark : .white, mark: isSun ? .white : .mark)
                    .frame(width: 170, height: 64)
            }
            if !isSun { Text(verbatim: LetterChart.alifNote).font(.footnote).opacity(0.8) }
        }
        .padding(24)
        .padding(.bottom, 12)
        .readableWidth()
    }
}

private struct LetterCard: View {
    @Environment(\.dismiss) private var dismiss
    let letter: ArabicLetter

    var body: some View {
        let isSun = letter.family == .sun
        VStack(alignment: .leading, spacing: 4) {
            LetterView(text: letter.character, ink: isSun ? .inkOnMark : .white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            Text(verbatim: letter.name).display(48)
            Text(verbatim: letter.sound).font(.title2)
            Text(isSun ? "A sun letter" : "A moon letter").font(.body).opacity(0.8).padding(.bottom, 16)
            Pill(title: "Close", isOnMark: isSun) { dismiss() }
                .environment(\.colorScheme, isSun ? .light : .dark)
                .padding(.horizontal, -8)
        }
        .foregroundStyle(isSun ? Color.inkOnMark : .white)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background((isSun ? Color.mark : .night).ignoresSafeArea())
        .presentationDetents([.fraction(0.62), .large])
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
                VStack(alignment: .leading, spacing: 20) {
                    if showsTranscript || !isVoiceReady {
                        LetterView(text: item.arabic)
                            .frame(maxWidth: .infinity)
                            .frame(height: 200)
                            .padding(.horizontal, 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(verbatim: item.romanised).display(44).minimumScaleFactor(0.5).lineLimit(1)
                            Text(verbatim: item.meaning ?? "").font(.title3).foregroundStyle(.secondary)
                        }
                        TimingStrip(segments: item.reading.bars)
                    }
                    controls(item)
                    HStack(spacing: 8) {
                        Pill(title: "Previous", isFilled: false) { move(-1, words.count) }.disabled(index == 0)
                        Pill(title: "Next word", isFilled: false) { move(1, words.count) }.disabled(index == words.count - 1)
                    }
                    .padding(.horizontal, -8)
                }
                .foregroundStyle(Color.ink)
                .padding(24)
                .readableWidth()
            }
            .background(Color.ground.ignoresSafeArea())
            .navigationTitle("Listening")
            .navigationBarTitleDisplayMode(.inline)
            .onDisappear { model.voice.stop() }
        }
    }

    private var isVoiceReady: Bool { model.preferences.usesDeviceVoice && model.voice.arabicVoice != nil }

    @ViewBuilder
    private func controls(_ item: LessonItem) -> some View {
        if isVoiceReady {
            VStack(alignment: .leading, spacing: 12) {
                Button(playTitle, systemImage: playSymbol) {
                    if model.voice.status == .idle {
                        model.voice.speak(item.arabic, rate: model.preferences.speechRate)
                    } else {
                        model.voice.togglePause()
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, -8)
                Pill(title: showsTranscript ? "Hide the word" : "Show the word", isFilled: false) { showsTranscript.toggle() }
                    .padding(.horizontal, -8)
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
                Pill(title: "Open settings", isFilled: false) { model.sheet = .settings }.padding(.horizontal, -8)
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
