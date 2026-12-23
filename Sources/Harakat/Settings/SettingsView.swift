import HarakatCore
import HarakatShared
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var confirmsReset = false
    @State private var export: StateFile?

    var body: some View {
        NavigationStack {
            Form {
                reading
                sound
                RemindersSection()
                Section {
                    Toggle("App haptics", isOn: binding(\.hapticsEnabled))
                    Picker("Lesson haptics", selection: binding(\.lessonHaptics.level)) {
                        ForEach(LessonHapticLevel.allCases) { Text($0.title).tag($0) }
                    }
                    .disabled(!model.preferences.hapticsEnabled)
                    NavigationLink("Haptics Lab") { HapticsLabView() }
                } header: {
                    Text("Haptics")
                } footer: {
                    Text("Turning this off stops every vibration Harakat starts. It doesn’t change iPhone settings.")
                }
                data
                Section("About") {
                    NavigationLink("Privacy") { PrivacyView() }
                    NavigationLink("Credits") { CreditsView() }
                    LabeledContent("Version", value: version)
                }
            }
            .groundedList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(model.preferences.appearance.colorScheme)
    }

    private var reading: some View {
        Section("Reading") {
            Picker("Appearance", selection: binding(\.appearance)) {
                ForEach(Appearance.allCases) { Text($0.title).tag($0) }
            }
            Toggle("Show sounds in Latin letters", isOn: binding(\.showsRomanisation))
            Toggle("Offer hints", isOn: binding(\.showsHints))
            NavigationLink("How sounds are written") { RomanisationKeyView() }
            VStack(alignment: .leading, spacing: 4) {
                ArabicText("السَّلَامُ", size: 52, mark: .mark)
                Text("Text follows the size you choose in iPhone Settings, Display & Brightness, Text Size.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var sound: some View {
        Section {
            if model.voice.arabicVoice != nil {
                Toggle("Use the iPhone’s Arabic voice", isOn: binding(\.usesDeviceVoice))
                if model.preferences.usesDeviceVoice { SpeechRateSlider() }
            } else {
                Text("This iPhone has no Arabic voice. You can add one in iPhone Settings, Accessibility, Read & Speak, Voices.")
                    .foregroundStyle(.secondary)
            }
            if !WordScanner.isSupported {
                Text("Scanning needs a newer version of iOS. You can paste Arabic instead.").foregroundStyle(.secondary)
            }
        } header: {
            Text("Sound")
        } footer: {
            Text("The voice is computer-made and hasn’t been checked by a teacher, so it only reads whole words. There are no human recordings yet.")
        }
    }

    private var data: some View {
        Section {
            Button("Export my data", systemImage: "square.and.arrow.up") {
                export = (try? FileStateStore.exportFile(model.state)).map(StateFile.init)
            }
            Button("Delete recordings", systemImage: "waveform.slash") {
                model.recorder.discard()
                VoiceRecorder.deleteAll()
            }
            Button("Reset progress", systemImage: "arrow.counterclockwise", role: .destructive) { confirmsReset = true }
        } header: {
            Text("Your data")
        } footer: {
            Text("Recordings are also deleted whenever you close the recorder.")
        }
        .confirmationDialog("Reset your progress?", isPresented: $confirmsReset, titleVisibility: .visible) {
            Button("Reset progress", role: .destructive) {
                model.updateState { $0.resetProgress() }
                dismiss()
                model.startSet(.shortVowels)
            }
        } message: {
            Text("This deletes your sets, answers and review dates. Saved examples, notebooks, haptic recipes and settings stay.")
        }
        .fileExporter(
            isPresented: Binding { export != nil } set: { if !$0 { export = nil } },
            document: export, contentType: .json, defaultFilename: "Harakat data"
        ) { _ in export = nil }
    }

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
    }

    private func binding<Value>(_ path: WritableKeyPath<Preferences, Value>) -> Binding<Value> {
        Binding { model.preferences[keyPath: path] } set: { value in
            model.updatePreferences { $0[keyPath: path] = value }
        }
    }
}

nonisolated struct StateFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct PrivacyView: View {
    var body: some View {
        List {
            Text("Harakat has no account, no ads and no tracking. It never connects to the internet.")
            Text("Your answers, notes and settings are stored on this iPhone. If you back up your iPhone, they’re part of that backup.")
            Text("Reminders are set on this iPhone, not sent from a server. Widgets read a copy of your review dates, kept on this iPhone too.")
            Text("Voice recordings are temporary. They’re deleted when you close the recorder, and any left behind are deleted the next time you open Harakat.")
            Text("Photos you scan are read on this iPhone and aren’t kept.")
            Text("Private practice stays in memory only. It’s gone when you leave it.")
        }
        .groundedList()
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CreditsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        List {
            Section("Lessons") {
                Text("Written for Harakat. The Arabic hasn’t been checked by a proficient reader yet.")
                LabeledContent("Lesson file version", value: "\(model.catalog.version)")
            }
            Section("Sound") {
                Text("No human recordings are included. When it’s turned on, speech comes from your iPhone’s own Arabic voice.")
            }
            Section("Design") {
                Text("The large Arabic letters are cut from Vazirmatn, © 2015 The Vazirmatn Project Authors, under the SIL Open Font License 1.1. Everything else uses Apple’s SF Symbols and SF Pro. The app icon was drawn for Harakat.")
            }
        }
        .groundedList()
        .navigationTitle("Credits")
        .navigationBarTitleDisplayMode(.inline)
    }
}
