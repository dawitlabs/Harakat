import HarakatCore
import HarakatShared
import SwiftUI

struct MoreView: View {
    @Environment(AppModel.self) private var model
    @State private var path: [Destination] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    ForEach(Destination.allCases) { destination in
                        NavigationLink(value: destination) { row(destination) }
                            .swipeActions { pinButton(destination) }
                            .contextMenu { pinButton(destination) }
                    }
                } footer: {
                    Text("Swipe a row to keep it in the tab bar. There’s room for two.")
                }
                if !model.preferences.pinned.isEmpty {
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
                            EditButton().font(.subheadline)
                        }
                    }
                }
                Section {
                    Button("Settings", systemImage: "gearshape") { model.sheet = .settings }.buttonStyle(.plain)
                }
            }
            .groundedList()
            .navigationTitle("More")
            .navigationDestination(for: Destination.self) { DestinationView(destination: $0) }
        }
    }

    private func row(_ destination: Destination) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: destination.title).font(.title3.weight(.semibold))
                Text(verbatim: destination.detail).font(.subheadline).foregroundStyle(.secondary)
            }
        } icon: {
            Image(systemName: destination.symbol).foregroundStyle(Color.ink)
        }
        .padding(.vertical, 8)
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

struct ExampleRow: View {
    @Environment(AppModel.self) private var model
    let item: LessonItem

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                if model.preferences.showsRomanisation { Text(verbatim: item.romanised).font(.title3.weight(.semibold)) }
                Text(verbatim: item.meaning ?? "Sound").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            ArabicText(item.arabic, size: 34, maxWidth: 150, mark: .mark)
        }
        .accessibilityElement(children: .combine)
    }
}

struct ReviewView: View {
    @Environment(AppModel.self) private var model

    private static let upcomingShown = 9

    var body: some View {
        let due = model.state.review.due(on: model.today).compactMap { model.catalog[$0] }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if due.isEmpty {
                    empty
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(verbatim: "\(due.count)").display(120)
                        Text(due.count == 1 ? "reading to look at again" : "readings to look at again").font(.title2)
                        Pill(title: "Review \(min(due.count, SetPlanner.setSize))", isOnMark: true) { model.startReview() }
                            .padding(.top, 24)
                            .padding(.horizontal, -8)
                    }
                    .foregroundStyle(Color.inkOnMark)
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background { Color.mark.padding(.top, -900) }
                    TileGrid(items: due).padding(16)
                }
            }
        }
        .background(Color.ground.ignoresSafeArea())
        .toolbarBackground(.hidden, for: .navigationBar)
        .navigationTitle(due.isEmpty ? "Review" : "")
        .navigationBarTitleDisplayMode(due.isEmpty ? .automatic : .inline)
    }

    private var empty: some View {
        let upcoming = model.state.review.upcoming(after: model.today).compactMap { model.catalog[$0] }
        return VStack(alignment: .leading, spacing: 20) {
            Text(verbatim: model.state.review.emptyMessage(today: model.today)).font(.title2)
            Text("A reading comes back after 1 day, then 3, 7, 14 and 30 as you get it right. Miss it and it starts again.")
                .font(.body)
                .foregroundStyle(.secondary)
            Pill(title: "Practise something new") {
                model.startSet(model.planner.suggestedTopic(review: model.state.review))
            }
            .padding(.horizontal, -8)
            if !upcoming.isEmpty {
                Text("Coming back").font(.title2.weight(.semibold)).padding(.top, 12).accessibilityAddTraits(.isHeader)
                TileGrid(items: Array(upcoming.prefix(Self.upcomingShown))).padding(.horizontal, -8)
            }
        }
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 24)
        .padding(.vertical, 12)
        .readableWidth()
    }
}

struct LearningProgressView: View {
    @Environment(AppModel.self) private var model

    private struct Met: Identifiable {
        let item: LessonItem
        let isMet: Bool
        var id: String { item.id }
    }

    var body: some View {
        let scored = model.state.attempts.filter { $0.isFirstTry && $0.isScored }
        let wall = wall
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(verbatim: "\(wall.filter(\.isMet).count)").display(112).contentTransition(.numericText())
                    Text(verbatim: "of \(wall.count) readings met").font(.title2)
                    Text(verbatim: scored.isEmpty
                        ? "Answer one question and it fills in here."
                        : "\(scored.filter(\.isCorrect).count) of \(scored.count) answers were right the first time.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }
                .accessibilityElement(children: .combine)
                FlowLayout(spacing: 16) {
                    ForEach(wall) { entry in
                        Button { model.sheet = .example(entry.item.id) } label: {
                            ArabicText(entry.item.arabic, size: 40, maxWidth: 300, mark: .mark)
                                .opacity(entry.isMet ? 1 : 0.16)
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityValue(entry.isMet ? "Met" : "Not met yet")
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(Topic.allCases.filter { $0 != .mixed }) { topic in topicRow(topic, scored) }
                }
                Text("Private practice isn’t counted.").font(.footnote).foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.ink)
            .padding(24)
            .readableWidth()
        }
        .background(Color.ground.ignoresSafeArea())
        .navigationTitle("Progress")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var wall: [Met] {
        let states = model.state.review.states
        let met = Set(model.catalog.items.filter { states[$0.id] != nil }.map(\.arabic))
        var seen: Set<String> = []
        let unique = model.catalog.items.filter { seen.insert($0.arabic).inserted }
        return unique.map { Met(item: $0, isMet: met.contains($0.arabic)) }
    }

    private func topicRow(_ topic: Topic, _ scored: [Attempt]) -> some View {
        let ids = Set(model.catalog.items(in: topic).map(\.id))
        let tries = scored.filter { ids.contains($0.itemID) }
        let right = tries.filter(\.isCorrect).count
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: topic.title).font(.title3.weight(.semibold))
                Spacer(minLength: 8)
                Text(verbatim: tries.isEmpty ? "Not started" : "\(right) of \(tries.count) right first time")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            TickProgress(count: ids.filter { model.state.review.states[$0] != nil }.count, total: ids.count)
        }
        .accessibilityElement(children: .combine)
    }
}
