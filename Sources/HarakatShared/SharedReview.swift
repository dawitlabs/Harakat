import Foundation
import HarakatCore

/// The review dates, copied to where the widgets can read them. Answers and notes stay with the app.
public nonisolated enum SharedReview {
    public static func read() -> ReviewBook? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(ReviewBook.self, from: data)
    }

    public static func write(_ review: ReviewBook) {
        guard let file, let data = try? JSONEncoder().encode(review) else { return }
        try? data.write(to: file, options: .atomic)
    }

    /// xtool puts a prefix on the app's ID, and on the group's too when it is signed in with an Apple ID.
    private static var file: URL? {
        guard var id = Bundle.main.bundleIdentifier else { return nil }
        if Bundle.main.bundleURL.pathExtension == "appex" { id = id.split(separator: ".").dropLast().joined(separator: ".") }
        let plain = id.hasPrefix("XTL-") ? id.split(separator: ".").dropFirst().joined(separator: ".") : id
        return [plain, id].lazy
            .compactMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.\($0)") }
            .first?.appending(path: "review.json")
    }
}
