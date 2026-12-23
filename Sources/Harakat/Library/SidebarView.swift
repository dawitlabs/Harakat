import HarakatCore
import HarakatShared
import SwiftUI

struct SidebarView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var scope: SearchIndex.Scope = .all
    @State private var showsArchive = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                SearchField(query: $query)
                IconButton(title: "Close history", symbol: "xmark") { model.isSidebarOpen = false }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            if query.isEmpty { history } else { results }
            Button {
                model.isSidebarOpen = false
                model.sheet = .settings
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .font(.title3.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: Space.choiceHeight, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Space.margin)
        }
    }

    private var history: some View {
        List {
            Section {
                Button("Home", systemImage: "house") { model.isSidebarOpen = false; model.leavePractice() }
                Button("New set", systemImage: "square.and.pencil") { model.startSet(model.session?.topic ?? .shortVowels) }
                Button("Private practice", systemImage: "eye.slash") {
                    model.startSet(model.session?.topic ?? .shortVowels, isPrivate: true)
                }
            }
            .font(.title3.weight(.medium))
            .buttonStyle(.plain)
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            let groups = SessionGroups(model.state.sessions, showsArchive: showsArchive)
            if groups.isEmpty {
                Text(showsArchive ? "No archived sets." : "Your finished sets will be listed here.")
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }
            if !groups.pinned.isEmpty {
                Section("Pinned") { ForEach(groups.pinned, content: SessionRow.init) }
            }
            ForEach(groups.days, id: \.title) { day in
                Section(day.title) { ForEach(day.sessions, content: SessionRow.init) }
            }
            Section {
                Button(showsArchive ? "Show recent sets" : "Show archive", systemImage: "archivebox") {
                    showsArchive.toggle()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private var results: some View {
        VStack(spacing: 0) {
            Picker("Search in", selection: $scope) {
                ForEach(SearchIndex.Scope.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Space.margin)
            .padding(.bottom, 8)
            SearchResults(query: query, scope: scope) { itemID in
                model.isSidebarOpen = false
                model.sheet = .example(itemID)
            }
        }
    }
}

struct SessionGroups {
    struct Day { let title: String; let sessions: [PracticeSession] }

    let pinned: [PracticeSession]
    let days: [Day]
    var isEmpty: Bool { pinned.isEmpty && days.isEmpty }

    init(_ sessions: [PracticeSession], showsArchive: Bool) {
        let visible = sessions.filter { $0.isArchived == showsArchive && !$0.isUntouched }
            .sorted { $0.updatedAt > $1.updatedAt }
        pinned = visible.filter(\.isPinned)
        let calendar = Calendar.autoupdatingCurrent
        var order: [Date] = []
        var byDay: [Date: [PracticeSession]] = [:]
        for session in visible where !session.isPinned {
            let day = calendar.startOfDay(for: session.updatedAt)
            if byDay[day] == nil { order.append(day) }
            byDay[day, default: []].append(session)
        }
        days = order.map { day in
            let title: String
            if calendar.isDateInToday(day) {
                title = "Today"
            } else if calendar.isDateInYesterday(day) {
                title = "Yesterday"
            } else {
                title = day.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Locale(identifier: "en")))
            }
            return Day(title: title, sessions: byDay[day] ?? [])
        }
    }
}

struct SessionRow: View {
    @Environment(AppModel.self) private var model
    let session: PracticeSession
    private let onRemove: (() -> Void)?

    init(_ session: PracticeSession) { self.init(session, onRemove: nil) }

    init(_ session: PracticeSession, onRemove: (() -> Void)?) {
        self.session = session
        self.onRemove = onRemove
    }

    var body: some View {
        Button { model.resume(session.id) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: session.title).font(.body.weight(.semibold)).lineLimit(1)
                    Text(verbatim: session.isComplete ? session.summary.sentence : "On \(session.progressLabel)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                LetterView(text: glyph).frame(width: 48, height: 40).accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .listRowBackground(Color.clear)
        .contextMenu { SessionActions(session: session) }
        .swipeActions(edge: .trailing) {
            Button("Delete", systemImage: "trash") { model.deleting = session.id }.tint(.red)
            Button("Archive", systemImage: "archivebox") {
                model.updateState { $0.update(session.id) { $0.isArchived.toggle() } }
            }
            .tint(.gray)
        }
        .swipeActions(edge: .leading) {
            if let onRemove {
                Button("Remove", systemImage: "minus.circle", action: onRemove).tint(.gray)
            }
            Button(session.isPinned ? "Unpin" : "Pin", systemImage: "pin") {
                model.updateState { $0.update(session.id) { $0.isPinned.toggle() } }
            }
            .tint(.harakatAccent)
        }
    }

    private var glyph: String {
        let hardest = session.troublesomeItem.flatMap { model.catalog[$0]?.arabic }
        return hardest ?? session.steps.first.flatMap { model.catalog[$0.itemID]?.arabic } ?? session.topic.sample
    }
}

struct SearchField: View {
    @Binding var query: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search Arabic, sound or meaning", text: $query)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
            if !query.isEmpty {
                Button("Clear search", systemImage: "xmark.circle.fill") { query = "" }
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: Space.hitTarget)
            }
        }
        .padding(.leading, 12)
        .frame(minHeight: Space.hitTarget)
        .background(Color.surface, in: .capsule)
    }
}

struct SearchResults: View {
    @Environment(AppModel.self) private var model
    let query: String
    let scope: SearchIndex.Scope
    let open: (String) -> Void

    var body: some View {
        let results = model.search.search(query, within: allowed)
        if results.isEmpty {
            ContentUnavailableView {
                Label("No matches", systemImage: "magnifyingglass")
            } description: {
                Text(verbatim: guidance)
            }
        } else {
            List(results) { result in
                Button { open(result.id) } label: { row(result) }.buttonStyle(.plain)
            }
            .listStyle(.plain)
        .scrollContentBackground(.hidden)
        }
    }

    private var allowed: Set<String>? {
        switch scope {
        case .all: nil
        case .saved: Set(model.state.savedItems)
        case .completed: Set(model.state.attempts.filter(\.isCorrect).map(\.itemID))
        }
    }

    private var guidance: String {
        switch scope {
        case .all: "Try the Arabic without marks, a sound like sa, or an English word."
        case .saved: "Nothing you’ve saved matches. Switch to All to search every lesson."
        case .completed: "Nothing you’ve answered matches. Switch to All to search every lesson."
        }
    }

    private func row(_ result: SearchResult) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(highlighted(result.item.romanised, isMatch: result.field == .romanised)).font(.title3.weight(.semibold))
                if let meaning = result.item.meaning {
                    Text(highlighted(meaning, isMatch: result.field == .meaning))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Text(highlighted(Topic.containing(result.item.unit).title, isMatch: result.field == .title))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            ArabicText(result.item.arabic, size: 34, maxWidth: 130, mark: .mark)
        }
        .contentShape(.rect)
    }

    private func highlighted(_ text: String, isMatch: Bool) -> AttributedString {
        var value = AttributedString(text)
        guard isMatch, let match = SearchIndex.highlight(query, in: text),
              let range = Range(match, in: value)
        else { return value }
        value[range].foregroundColor = .harakatAccent
        value[range].underlineStyle = .single
        return value
    }
}
