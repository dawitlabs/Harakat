import HarakatCore
import SwiftUI

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @State private var path: [Destination] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    ForEach(Destination.allCases) { destination in
                        NavigationLink(value: destination) {
                            Label(destination.title, systemImage: destination.symbol).frame(minHeight: Space.hitTarget)
                        }
                        .swipeActions { pinButton(destination) }
                        .contextMenu { pinButton(destination) }
                    }
                }
                Section {
                    ForEach(model.preferences.pinned) { destination in
                        Label(destination.title, systemImage: destination.symbol)
                    }
                    .onMove { from, to in model.updatePreferences { $0.pinned.move(fromOffsets: from, toOffset: to) } }
                    .onDelete { offsets in model.updatePreferences { $0.pinned.remove(atOffsets: offsets) } }
                } header: {
                    HStack {
                        Text("In the tab bar")
                        Spacer()
                        if !model.preferences.pinned.isEmpty { EditButton().font(.subheadline) }
                    }
                } footer: {
                    Text("Pin up to two. Swipe a destination above to pin it.")
                }
                Section {
                    Button("Settings", systemImage: "gearshape") { model.sheet = .settings }.buttonStyle(.plain)
                }
            }
            .navigationTitle("More")
            .navigationDestination(for: Destination.self) { DestinationView(destination: $0) }
        }
    }

    @ViewBuilder
    private func pinButton(_ destination: Destination) -> some View {
        let isPinned = model.preferences.pinned.contains(destination)
        Button(isPinned ? "Unpin" : "Pin to tab bar", systemImage: isPinned ? "pin.slash" : "pin") {
            model.updatePreferences { $0.togglePin(destination) }
        }
        .tint(.harakatAccent)
        .disabled(!isPinned && model.preferences.pinned.count >= Preferences.maximumPins)
    }
}

struct LessonsView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var opened: String?

    var body: some View {
        Group {
            if query.isEmpty {
                List(Topic.allCases.filter { $0 != .mixed }) { topic in
                    NavigationLink {
                        TopicDetailView(topic: topic)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: topic.title).font(.body.weight(.medium))
                                Text(verbatim: progress(topic)).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 12)
                            ArabicText(topic.sample, size: 28)
                        }
                        .frame(minHeight: Space.choiceHeight)
                    }
                }
                .listStyle(.plain)
            } else {
                SearchResults(query: query, scope: .all) { opened = $0 }
            }
        }
        .navigationTitle("Lessons")
        .searchable(text: $query, prompt: "Arabic, sound or meaning")
        .navigationDestination(item: $opened) { ExampleView(itemID: $0) }
    }

    private func progress(_ topic: Topic) -> String {
        let items = model.catalog.items(in: topic)
        let met = items.filter { model.state.review.states[$0.id] != nil }.count
        return "\(met) of \(items.count) practised"
    }
}

struct TopicDetailView: View {
    @Environment(AppModel.self) private var model
    let topic: Topic

    var body: some View {
        List {
            Section {
                Text(verbatim: topic.preview)
                Button("Practise five") { model.startSet(topic) }
                    .buttonStyle(PrimaryButtonStyle())
                    .listRowSeparator(.hidden)
            }
            Section("Examples") {
                ForEach(model.catalog.items(in: topic)) { item in
                    NavigationLink { ExampleView(itemID: item.id) } label: { ExampleRow(item: item) }
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ExampleRow: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                if model.preferences.showsRomanisation { Text(verbatim: item.romanised) }
                Text(verbatim: item.meaning ?? "Sound fragment").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            ArabicText(item.arabic, size: 28)
        }
    }
}

struct ExampleView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let itemID: String
    @State private var lens: Reading?

    var body: some View {
        if let item = model.catalog[itemID] {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    ArabicText(item.arabic, size: item.isFragment ? 88 : 60, relativeTo: .largeTitle)
                        .frame(maxWidth: .infinity)
                        .contextMenu {
                            Button("Copy with marks", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.arabic }
                        }
                    VStack(alignment: .leading, spacing: 4) {
                        if model.preferences.showsRomanisation { Text(verbatim: item.romanised).font(.title2) }
                        Text(verbatim: item.meaning ?? "A sound fragment, not a word").foregroundStyle(.secondary)
                    }
                    if item.kind != .concept || item.meaning != nil { TimingStrip(segments: item.reading.bars) }
                    Text(verbatim: item.why).textSelection(.enabled)
                    if model.canSpeak(item) {
                        Button("Hear the iPhone voice", systemImage: "speaker.wave.2") {
                            model.voice.speak(item.arabic, rate: model.preferences.speechRate)
                        }
                        .frame(minHeight: Space.hitTarget)
                    }
                    if let contrast = item.contrast {
                        Button("Compare with \(contrast.romanised)") { lens = contrast }
                            .buttonStyle(QuietButtonStyle())
                    }
                    Button("Practise this") {
                        dismiss()
                        model.sheet = nil
                        model.practise([item.id], title: item.romanised)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(Space.margin)
                .readableWidth()
            }
            .navigationTitle(Topic.containing(item.unit).title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Example actions", systemImage: "ellipsis") {
                        Button(isSaved ? "Remove from saved" : "Save", systemImage: isSaved ? "bookmark.fill" : "bookmark") {
                            model.toggleSaved(item.id)
                        }
                        ShareLink(item: item.shareText)
                    }
                }
            }
            .sheet(item: $lens) { SoundLensView(first: item.reading, second: $0) }
            .onDisappear { model.voice.stop() }
        } else {
            ContentUnavailableView(
                "This example isn’t available", systemImage: "questionmark",
                description: Text("It may have been removed in an update. Search for the word to find a similar one.")
            )
        }
    }

    private var isSaved: Bool { model.state.savedItems.contains(itemID) }
}

extension Reading: @retroactive Identifiable {
    public var id: String { arabic + romanised }
}

struct ReviewView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let due = model.state.review.due(on: model.today).compactMap { model.catalog[$0] }
        Group {
            if due.isEmpty {
                ContentUnavailableView(
                    "Nothing due today", systemImage: "arrow.counterclockwise",
                    description: Text(verbatim: model.state.review.emptyMessage(today: model.today))
                )
            } else {
                List {
                    Button("Review \(min(due.count, SetPlanner.setSize))") { model.startReview() }
                        .buttonStyle(PrimaryButtonStyle())
                        .listRowSeparator(.hidden)
                    Section("Waiting") {
                        ForEach(due) { item in
                            NavigationLink { ExampleView(itemID: item.id) } label: { ExampleRow(item: item) }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle("Review")
    }
}

struct LearningProgressView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let scored = model.state.attempts.filter { $0.isFirstTry && $0.isScored }
        Group {
            if scored.isEmpty {
                ContentUnavailableView(
                    "No answers yet", systemImage: "chart.bar",
                    description: Text("Answer one question and it will be counted here.")
                )
            } else {
                List {
                    Section {
                        LabeledContent("Answers right first time", value: "\(scored.filter(\.isCorrect).count) of \(scored.count)")
                        LabeledContent("Examples practised", value: "\(model.state.review.states.count) of \(model.catalog.items.count)")
                    } footer: {
                        Text("Private practice isn’t counted.")
                    }
                    Section("By topic") {
                        ForEach(Topic.allCases.filter { $0 != .mixed }) { topic in topicRow(topic, scored) }
                    }
                }
            }
        }
        .navigationTitle("Progress")
    }

    private func topicRow(_ topic: Topic, _ scored: [Attempt]) -> some View {
        let ids = Set(model.catalog.items(in: topic).map(\.id))
        let tries = scored.filter { ids.contains($0.itemID) }
        let right = tries.filter(\.isCorrect).count
        return VStack(alignment: .leading, spacing: 6) {
            LabeledContent(topic.title, value: tries.isEmpty ? "Not started" : "\(right) of \(tries.count)")
            ProgressView(value: Double(right), total: Double(max(1, tries.count))).accessibilityHidden(true)
        }
        .padding(.vertical, 4)
    }
}
