import HarakatCore
import SwiftUI

@main
struct HarakatApp: App {
    @State private var model = HarakatApp.makeModel()

    var body: some Scene {
        WindowGroup {
            if let model {
                root.environment(model)
            } else {
                ContentUnavailableView(
                    "The lessons didn’t load",
                    systemImage: "exclamationmark.triangle",
                    description: Text("Delete Harakat and install it again. The copy on this iPhone is incomplete.")
                )
            }
        }
    }

    @ViewBuilder
    private var root: some View {
        #if DEBUG
        Group {
            if let page = ScreenCheck.page { page } else { RootView() }
        }
        .frame(width: ScreenCheck.size?.width, height: ScreenCheck.size?.height)
        #else
        RootView()
        #endif
    }

    private static func makeModel() -> AppModel? {
        guard let catalog = try? Catalog.bundled() else { return nil }
        #if DEBUG
        if let staged = ScreenCheck.model(catalog: catalog) { return staged }
        #endif
        let folder = URL.applicationSupportDirectory.appending(path: "Harakat", directoryHint: .isDirectory)
        return AppModel(catalog: catalog, store: FileStateStore(directory: folder), haptics: CoreHapticsEngine(), reminders: Reminders(catalog: catalog))
    }
}
