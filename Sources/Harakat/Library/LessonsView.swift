import HarakatCore
import HarakatShared
import SwiftUI

struct LessonsView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var opened: String?

    var body: some View {
        Group {
            if query.isEmpty {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(Topic.allCases.filter { $0 != .mixed }) { topic in
                            NavigationLink { TopicDetailView(topic: topic) } label: { TopicCard(topic: topic) }
                                .buttonStyle(PressStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .readableWidth()
                }
            } else {
                SearchResults(query: query, scope: .all) { opened = $0 }
            }
        }
        .background(Color.ground.ignoresSafeArea())
        .navigationTitle("Lessons")
        .searchable(text: $query, prompt: "Arabic, sound or meaning")
        .navigationDestination(item: $opened) { ExampleView(itemID: $0) }
    }
}

struct TopicCard: View {
    @Environment(AppModel.self) private var model
    let topic: Topic

    var body: some View {
        let items = model.catalog.items(in: topic)
        let met = items.filter { model.state.review.states[$0.id] != nil }.count
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: topic.title).font(.title2.weight(.semibold))
                Text(verbatim: topic.preview).font(.subheadline).foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                TickProgress(count: met, total: items.count).padding(.top, 8)
            }
            Spacer(minLength: 0)
            LetterView(text: topic.sample).frame(width: 112, height: 88).accessibilityHidden(true)
        }
        .foregroundStyle(Color.ink)
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: "\(met) of \(items.count) practised"))
    }
}

/// A flooded band with one letter in it, running up under the bar at the top.
struct LetterHeader: View {
    let text: String
    var active: SoundSegment.Role?
    var action: (() -> Void)?

    var body: some View {
        LetterView(text: text, ink: .inkOnMark, mark: .white, active: active)
            .frame(maxWidth: .infinity)
            .frame(height: 230)
            .padding(.horizontal, 56)
            .padding(.top, 8)
            .padding(.bottom, 44)
            .contentShape(.rect)
            .onTapGesture { action?() }
            .background {
                Color.mark.padding(.top, -900)
            }
    }
}

struct TopicDetailView: View {
    @Environment(AppModel.self) private var model
    let topic: Topic

    var body: some View {
        let items = model.catalog.items(in: topic)
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                LetterHeader(text: topic.sample)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: topic.title).display(42)
                    Text(verbatim: topic.preview).font(.title3).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                Pill(title: "Practise five") { model.startSet(topic) }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                TileGrid(items: items).padding(.horizontal, 16)
            }
            .padding(.bottom, 24)
            .foregroundStyle(Color.ink)
        }
        .flooded()
    }
}

extension View {
    /// For screens that open on a flooded band: no bar behind it and dark controls on top.
    func flooded() -> some View {
        background(Color.ground.ignoresSafeArea())
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct TileGrid: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    let items: [LessonItem]
    var remove: ((LessonItem) -> Void)?

    private static let shortReading = 6

    var body: some View {
        let hasWords = items.contains { $0.romanised.count > Self.shortReading } || typeSize.isAccessibilitySize
        LazyVGrid(columns: [GridItem(.adaptive(minimum: hasWords ? 150 : 102), spacing: 8)], spacing: 8) {
            ForEach(items) { item in
                NavigationLink { ExampleView(itemID: item.id) } label: { tile(item) }
                    .buttonStyle(PressStyle())
                    .contextMenu {
                        Button("Copy with marks", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.arabic }
                        ShareLink(item: item.shareText)
                        if let remove {
                            Button("Remove", systemImage: "minus.circle", role: .destructive) { remove(item) }
                        }
                    }
            }
        }
    }

    private func tile(_ item: LessonItem) -> some View {
        let isMet = model.state.review.states[item.id] != nil
        return VStack(spacing: 10) {
            LetterView(text: item.arabic, isRoomy: true).frame(height: 84)
            if model.preferences.showsRomanisation {
                Text(verbatim: item.romanised)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Capsule()
                .fill(isMet ? Color.mark : .ink.opacity(0.12))
                .frame(width: 20, height: 4)
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .background(Color.surface, in: .rect(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityValue(isMet ? "Practised" : "Not practised yet")
    }
}

struct ExampleView: View {
    @Environment(AppModel.self) private var model
    let itemID: String

    var body: some View {
        if let item = model.catalog[itemID] {
            ExampleDetail(item: item, haptics: model.haptics)
        } else {
            ContentUnavailableView(
                "This example isn’t available", systemImage: "questionmark",
                description: Text("It may have been removed in an update. Search for the word to find a similar one.")
            )
        }
    }
}

private struct ExampleDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: LessonItem
    @State private var player: SoundPlayer
    @State private var lens: Reading?

    init(item: LessonItem, haptics: HapticController) {
        self.item = item
        _player = State(initialValue: SoundPlayer(haptics: haptics))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                LetterHeader(text: item.arabic, active: active, action: play)
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 4) {
                        if model.preferences.showsRomanisation {
                            Text(verbatim: item.romanised).display(48).minimumScaleFactor(0.5).lineLimit(2)
                        }
                        Text(verbatim: item.meaning ?? "A sound, not a whole word").font(.title3).foregroundStyle(.secondary)
                    }
                    if item.kind != .concept || item.meaning != nil {
                        SoundStrip(
                            segments: item.reading.segments, pattern: model.rhythm(for: item.reading), label: item.romanised,
                            player: player, height: 76, ink: .ink, vowel: .mark
                        )
                    }
                    Text(verbatim: item.why).font(.title3).textSelection(.enabled)
                    VStack(spacing: 8) {
                        Pill(title: "Practise this") {
                            dismiss()
                            model.sheet = nil
                            model.practise([item.id], title: item.romanised)
                        }
                        if let contrast = item.contrast {
                            Pill(title: "Compare with \(contrast.romanised)", isFilled: false) { lens = contrast }
                        }
                        if model.canSpeak(item) {
                            Pill(title: "Hear the iPhone voice", isFilled: false) {
                                model.voice.speak(item.arabic, rate: model.preferences.speechRate)
                            }
                        }
                    }
                    .padding(.horizontal, -8)
                }
                .padding(24)
                .readableWidth()
            }
            .foregroundStyle(Color.ink)
        }
        .flooded()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(isSaved ? "Remove from saved" : "Save", systemImage: isSaved ? "bookmark.fill" : "bookmark") {
                    model.toggleSaved(item.id)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Example actions", systemImage: "ellipsis") {
                    Button("Copy with marks", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.arabic }
                    ShareLink(item: item.shareText)
                    Menu("Add to notebook", systemImage: "book.closed") {
                        ForEach(model.state.notebooks) { notebook in
                            Button(notebook.name) { model.add(item.id, to: notebook.id) }
                        }
                        Button("New notebook", systemImage: "plus") {
                            model.add(item.id, to: model.addNotebook(named: "Notebook \(model.state.notebooks.count + 1)"))
                        }
                    }
                }
            }
            if #available(iOS 26, *) { ToolbarSpacer(.fixed, placement: .topBarTrailing) }
        }
        .sheet(item: $lens) { SoundLensView(first: item.reading, second: $0) }
        .onDisappear {
            player.reset()
            model.voice.stop()
        }
    }

    private var isSaved: Bool { model.state.savedItems.contains(item.id) }

    private var active: SoundSegment.Role? {
        guard !reduceMotion, item.isFragment, let active = player.active else { return nil }
        return item.reading.segments.first { $0.id == active }?.role
    }

    private func play() {
        guard item.kind != .concept || item.meaning != nil else { return }
        player.play(item.reading.segments, pattern: model.rhythm(for: item.reading), label: item.romanised)
    }
}

extension Reading: @retroactive Identifiable {
    public var id: String { arabic + romanised }
}
