import HarakatCore
import SwiftUI

struct SessionDialogs: ViewModifier {
    @Environment(AppModel.self) private var model
    @State private var name = ""

    func body(content: Content) -> some View {
        content
            .alert("Rename set", isPresented: isShown(\.renaming), presenting: model.renaming) { id in
                TextField("Name", text: $name)
                Button("Save") { rename(id) }
                Button("Cancel", role: .cancel) {}
            }
            .onChange(of: model.renaming) { _, id in
                if let id { name = model.state.session(id)?.title ?? "" }
            }
            .confirmationDialog(
                "Delete this set?", isPresented: isShown(\.deleting), titleVisibility: .visible, presenting: model.deleting
            ) { id in
                Button("Delete set", role: .destructive) { delete(id) }
            } message: { _ in
                Text("The conversation is removed. What you’ve learned and your review dates stay.")
            }
    }

    private func isShown(_ path: ReferenceWritableKeyPath<AppModel, UUID?>) -> Binding<Bool> {
        Binding { model[keyPath: path] != nil } set: { if !$0 { model[keyPath: path] = nil } }
    }

    private func rename(_ id: UUID) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        model.updateState { $0.update(id) { $0.title = trimmed } }
    }

    private func delete(_ id: UUID) {
        let wasOpen = model.privateSession == nil && model.state.activeSessionID == id
        model.updateState { $0.deleteSession(id) }
        if wasOpen { model.leavePractice() }
    }
}

struct SaveProblemBanner: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        VStack(spacing: 0) {
            if model.saveFailed {
                HStack(alignment: .firstTextBaseline) {
                    Label("Your last answer isn’t saved yet. Free some space, then try again.", systemImage: "externaldrive.badge.exclamationmark")
                        .font(.subheadline)
                    Spacer()
                    Button("Try again") { model.persist() }.font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, Space.margin)
                .padding(.vertical, 10)
                .background(.bar)
            }
            content
        }
    }
}
