import HarakatCore
import SwiftUI

@main
struct HarakatApp: App {
    @State private var model = HarakatApp.makeModel()

    var body: some Scene {
        WindowGroup {
            if let model {
                RootView().environment(model)
            } else {
                ContentUnavailableView(
                    "The lessons didn’t load",
                    systemImage: "exclamationmark.triangle",
                    description: Text("Delete Harakat and install it again. The copy on this iPhone is incomplete.")
                )
            }
        }
    }

    private static func makeModel() -> AppModel? {
        guard let catalog = try? Catalog.bundled() else { return nil }
        let folder = URL.applicationSupportDirectory.appending(path: "Harakat", directoryHint: .isDirectory)
        return AppModel(catalog: catalog, store: FileStateStore(directory: folder), haptics: CoreHapticsEngine())
    }
}
