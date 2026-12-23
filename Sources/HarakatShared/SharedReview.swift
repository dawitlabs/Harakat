import Foundation
import HarakatCore

/// The review dates, copied to where the widgets can read them. Answers and notes stay with the app.
public nonisolated enum SharedReview {
    public static func read() -> ReviewBook {
        guard let file, let data = try? Data(contentsOf: file) else { return ReviewBook() }
        return (try? JSONDecoder().decode(ReviewBook.self, from: data)) ?? ReviewBook()
    }

    public static func write(_ review: ReviewBook) {
        guard let file, let data = try? JSONEncoder().encode(review) else { return }
        try? data.write(to: file, options: .atomic)
    }

    /// Signing can put a prefix on every ID, so the group is worked out from the app's own.
    private static var file: URL? {
        guard var id = Bundle.main.bundleIdentifier else { return nil }
        if Bundle.main.bundleURL.pathExtension == "appex" { id = id.split(separator: ".").dropLast().joined(separator: ".") }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.\(id)")?.appending(path: "review.json")
    }
}
