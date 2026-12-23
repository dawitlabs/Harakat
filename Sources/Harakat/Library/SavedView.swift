import HarakatCore
import HarakatShared
import SwiftUI

struct SavedView: View {
    @Environment(AppModel.self) private var model
    @State private var newName = ""
    @State private var isNaming = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                VStack(alignment: .leading, spacing: 12) {
                    if saved.isEmpty {
                        Text("Tap the bookmark on any answer to keep it here.").font(.title3).foregroundStyle(.secondary)
                    } else {
                        TileGrid(items: saved) { model.toggleSaved($0.id) }.padding(.horizontal, -8)
                        Pill(title: "Practise these") {
                            model.practise(Array(saved.prefix(SetPlanner.setSize)).map(\.id), title: "Saved examples")
                        }
                        .padding(.horizontal, -8)
                        .padding(.top, 8)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Notebooks").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    ForEach(model.state.notebooks) { notebook in
                        NavigationLink { NotebookView(id: notebook.id) } label: { cover(notebook) }
                            .buttonStyle(PressStyle())
                            .padding(.horizontal, -8)
                    }
                    Pill(title: "New notebook", isFilled: false) { isNaming = true }.padding(.horizontal, -8)
                }
                if !model.state.notes.isEmpty { notes }
            }
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .readableWidth()
        }
        .background(Color.ground.ignoresSafeArea())
        .navigationTitle("Saved")
        .alert("New notebook", isPresented: $isNaming) {
            TextField("Name", text: $newName)
            Button("Create") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { _ = model.addNotebook(named: name) }
                newName = ""
            }
            Button("Cancel", role: .cancel) { newName = "" }
        }
    }

    private var saved: [LessonItem] { model.state.savedItems.compactMap { model.catalog[$0] } }

    private func cover(_ notebook: Notebook) -> some View {
        let count = notebook.itemIDs.count + notebook.sessionIDs.count
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: notebook.name).font(.title3.weight(.semibold))
                Text(verbatim: count == 0 ? "Empty" : "\(count) saved").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            ForEach(notebook.itemIDs.prefix(3).compactMap { model.catalog[$0] }) { item in
                LetterView(text: item.arabic).frame(width: 52, height: 44)
            }
            .accessibilityHidden(true)
        }
        .foregroundStyle(Color.ink)
        .card()
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your words").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Text("Words you added yourself. Harakat doesn’t grade them.").font(.subheadline).foregroundStyle(.secondary)
            ForEach(model.state.notes) { note in
                HStack {
                    IconButton(title: "Delete \(note.text)", symbol: "trash") {
                        model.updateState { $0.notes.removeAll { $0.id == note.id } }
                    }
                    Spacer(minLength: 12)
                    ArabicParagraph(text: note.text)
                }
                Divider()
            }
        }
    }
}

struct NotebookView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var name = ""
    @State private var isRenaming = false
    @State private var confirmsRemoval = false

    var body: some View {
        if let notebook = model.state.notebooks.first(where: { $0.id == id }) {
            List {
                if notebook.itemIDs.isEmpty, notebook.sessionIDs.isEmpty {
                    Text("Empty. Choose “Add to notebook” from an example or a set.").foregroundStyle(.secondary)
                }
                Section {
                    ForEach(notebook.itemIDs.compactMap { model.catalog[$0] }) { item in
                        NavigationLink { ExampleView(itemID: item.id) } label: { ExampleRow(item: item) }
                            .contextMenu { moveMenu(item.id) }
                            .swipeActions {
                                Button("Remove", systemImage: "minus.circle") { remove(item.id) }.tint(.gray)
                            }
                    }
                }
                Section {
                    ForEach(notebook.sessionIDs.compactMap { model.state.session($0) }) { session in
                        SessionRow(session) { change { $0.sessionIDs.removeAll { $0 == session.id } } }
                    }
                }
            }
            .groundedList()
            .navigationTitle(notebook.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Menu("Notebook actions", systemImage: "ellipsis") {
                    Button("Rename", systemImage: "pencil") { name = notebook.name; isRenaming = true }
                    Button("Delete notebook", systemImage: "trash", role: .destructive) { confirmsRemoval = true }
                }
            }
            .alert("Rename notebook", isPresented: $isRenaming) {
                TextField("Name", text: $name)
                Button("Save") {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { change { $0.name = trimmed } }
                }
                Button("Cancel", role: .cancel) {}
            }
            .confirmationDialog("Delete this notebook?", isPresented: $confirmsRemoval, titleVisibility: .visible) {
                Button("Delete notebook", role: .destructive) {
                    model.updateState { $0.notebooks.removeAll { $0.id == id } }
                    dismiss()
                }
            } message: {
                Text("The examples and sets inside it stay in Harakat, along with your progress.")
            }
        }
    }

    @ViewBuilder
    private func moveMenu(_ itemID: String) -> some View {
        ForEach(model.state.notebooks.filter { $0.id != id }) { other in
            Button("Move to \(other.name)", systemImage: "arrow.right") {
                remove(itemID)
                model.updateState { state in
                    guard let index = state.notebooks.firstIndex(where: { $0.id == other.id }),
                          !state.notebooks[index].itemIDs.contains(itemID) else { return }
                    state.notebooks[index].itemIDs.append(itemID)
                }
            }
        }
        if let item = model.catalog[itemID] { ShareLink(item: item.shareText) }
    }

    private func remove(_ itemID: String) {
        change { $0.itemIDs.removeAll { $0 == itemID } }
    }

    private func change(_ body: (inout Notebook) -> Void) {
        model.updateState { state in
            guard let index = state.notebooks.firstIndex(where: { $0.id == id }) else { return }
            body(&state.notebooks[index])
        }
    }
}

struct NotebookPicker: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let itemID: String?
    let sessionID: UUID?
    @State private var name = ""

    var body: some View {
        NavigationStack {
            List {
                Section("New notebook") {
                    HStack {
                        TextField("Name", text: $name)
                        Button("Create") { add(to: model.addNotebook(named: trimmed)) }.disabled(trimmed.isEmpty)
                    }
                }
                if !model.state.notebooks.isEmpty {
                    Section("Your notebooks") {
                        ForEach(model.state.notebooks) { notebook in
                            Button(notebook.name) { add(to: notebook.id) }.buttonStyle(.plain)
                        }
                    }
                }
            }
            .groundedList()
            .navigationTitle("Add to notebook")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func add(to id: UUID) {
        model.updateState { state in
            guard let index = state.notebooks.firstIndex(where: { $0.id == id }) else { return }
            if let itemID, !state.notebooks[index].itemIDs.contains(itemID) {
                state.notebooks[index].itemIDs.append(itemID)
            }
            if let sessionID, !state.notebooks[index].sessionIDs.contains(sessionID) {
                state.notebooks[index].sessionIDs.append(sessionID)
            }
        }
        model.play(.saved)
        dismiss()
    }
}

struct SavedPicker: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        SheetStack {
            Group {
                let saved = model.state.savedItems.compactMap { model.catalog[$0] }
                if saved.isEmpty {
                    ContentUnavailableView(
                        "Nothing saved yet", systemImage: "bookmark",
                        description: Text("Tap the bookmark on any answer to keep it here.")
                    )
                } else {
                    ScrollView { TileGrid(items: saved).padding(16) }
                }
            }
            .background(Color.ground.ignoresSafeArea())
            .navigationTitle("Saved examples")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct ReportIssueView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let itemID: String
    @State private var text = ""

    var body: some View {
        NavigationStack {
            Form {
                if let item = model.catalog[itemID] {
                    Section { ReadingLine(reading: item.reading) }
                }
                Section {
                    TextField("What looks wrong?", text: $text, axis: .vertical).lineLimit(3...8)
                } footer: {
                    Text("This is stored on your iPhone only. It’s included when you export your data from Settings.")
                }
            }
            .groundedList()
            .navigationTitle("Report a problem")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        model.reportIssue(text.trimmingCharacters(in: .whitespacesAndNewlines), for: itemID)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
