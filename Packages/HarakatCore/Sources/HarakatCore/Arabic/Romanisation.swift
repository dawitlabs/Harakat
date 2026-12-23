import Foundation

public enum Romanisation {
    public struct KeyEntry: Identifiable, Sendable {
        public let symbol: String
        public let meaning: String
        public var id: String { symbol }
    }

    public static let key: [KeyEntry] = [
        KeyEntry(symbol: "ā ī ū", meaning: "A held vowel. Type aa, ii or uu if you prefer."),
        KeyEntry(symbol: "ss, rr", meaning: "A held consonant, written twice."),
        KeyEntry(symbol: "sh th dh kh gh", meaning: "One sound each, written with two letters."),
        KeyEntry(symbol: "ʿ", meaning: "The letter ʿayn, a squeeze deep in the throat."),
        KeyEntry(symbol: "ʾ", meaning: "Hamzah, the catch in the middle of “uh-oh”."),
        KeyEntry(symbol: "ḥ ṣ ḍ ṭ ẓ", meaning: "Dotted letters are heavier or deeper than the plain ones."),
    ]

    public static func normalise(_ text: String) -> String {
        var result = text.lowercased().precomposedStringWithCanonicalMapping
        for (typed, held) in [("aa", "ā"), ("ii", "ī"), ("uu", "ū")] {
            result = result.replacingOccurrences(of: typed, with: held)
        }
        for quote in ["'", "‘", "’", "`"] {
            result = result.replacingOccurrences(of: quote, with: "ʿ")
        }
        return result.filter { !$0.isWhitespace && $0 != "-" }
    }

    static let digraphs: Set<String> = ["sh", "th", "dh", "kh", "gh"]
    static let shortVowels: Set<Character> = ["a", "i", "u"]
    static let longVowels: Set<Character> = ["ā", "ī", "ū"]
}
