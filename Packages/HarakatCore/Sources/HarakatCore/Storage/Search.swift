import Foundation

public struct SearchResult: Equatable, Identifiable, Sendable {
    public enum Field: Sendable { case title, arabic, meaning, romanised }

    public let item: LessonItem
    public let field: Field
    public let isExact: Bool
    public var id: String { item.id }
}

public struct SearchIndex: Sendable {
    public enum Scope: String, CaseIterable, Identifiable, Sendable {
        case all = "All", saved = "Saved", completed = "Completed"
        public var id: String { rawValue }
    }

    private struct Row: Sendable {
        let item: LessonItem
        let arabic: String
        let romanised: String
        let meaning: String
        let title: String
    }

    private let rows: [Row]

    public init(catalog: Catalog) {
        rows = catalog.items.map { item in
            Row(
                item: item, arabic: Self.foldArabic(item.arabic), romanised: Self.foldLatin(item.romanised),
                meaning: Self.foldLatin(item.meaning ?? ""),
                title: Self.foldLatin(Topic.containing(item.unit).title)
            )
        }
    }

    public func search(_ query: String, within allowed: Set<String>? = nil) -> [SearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let candidates = rows.filter { allowed?.contains($0.item.id) ?? true }
        let results = Arabic.containsArabic(trimmed)
            ? searchArabic(trimmed, in: candidates) : searchLatin(trimmed, in: candidates)
        return results.enumerated()
            .sorted { ($0.element.isExact ? 0 : 1, $0.offset) < ($1.element.isExact ? 0 : 1, $1.offset) }
            .map(\.element)
    }

    private func searchArabic(_ query: String, in rows: [Row]) -> [SearchResult] {
        let folded = Self.foldArabic(query)
        guard !folded.isEmpty else { return [] }
        return rows.filter { $0.arabic.contains(folded) }.map {
            SearchResult(item: $0.item, field: .arabic, isExact: Arabic.matches($0.item.arabic, query))
        }
    }

    private func searchLatin(_ query: String, in rows: [Row]) -> [SearchResult] {
        let folded = Self.foldLatin(query)
        let precise = Romanisation.normalise(query)
        guard !folded.isEmpty else { return [] }
        return rows.compactMap { row in
            if row.romanised.contains(folded) {
                let exact = Romanisation.normalise(row.item.romanised) == precise
                return SearchResult(item: row.item, field: .romanised, isExact: exact)
            }
            if row.meaning.contains(folded) {
                return SearchResult(item: row.item, field: .meaning, isExact: row.meaning == folded)
            }
            return row.title.contains(folded) ? SearchResult(item: row.item, field: .title, isExact: false) : nil
        }
    }

    public static func foldArabic(_ text: String) -> String {
        let folds: [Unicode.Scalar: Unicode.Scalar] = [
            "أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ة": "ه", "ؤ": "و", "ئ": "ي",
        ]
        var view = String.UnicodeScalarView()
        for scalar in Arabic.withoutMarks(text).unicodeScalars where scalar != "\u{0640}" {
            view.append(folds[scalar] ?? scalar)
        }
        return String(view).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func foldLatin(_ text: String) -> String {
        let plain = Romanisation.normalise(text)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
        return plain.filter { !"ʿʾ“”".contains($0) }
    }

    public static func highlight(_ query: String, in text: String) -> Range<String.Index>? {
        text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en"))
    }
}

public enum TextImport {
    public struct Word: Equatable, Identifiable, Sendable {
        public let id: Int
        public let text: String
        public let matches: [String]
        public var isKnown: Bool { !matches.isEmpty }
    }

    public static let maximumCharacters = 5_000

    public static func words(in text: String, catalog: Catalog) -> [Word] {
        let allowed = String(text.prefix(maximumCharacters)).map { character -> Character in
            character.unicodeScalars.allSatisfy { Arabic.isLetter($0) || Arabic.isMark($0) } ? character : " "
        }
        var seen: Set<String> = []
        let unique = String(allowed).split(separator: " ").map { Arabic.canonical(String($0)) }.filter { seen.insert($0).inserted }
        return unique.enumerated().map { index, word in
            Word(id: index, text: word, matches: catalog.items.filter { Arabic.matches($0.arabic, word) }.map(\.id))
        }
    }
}
