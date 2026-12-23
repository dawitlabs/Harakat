public enum Topic: String, Codable, CaseIterable, Identifiable, Sendable {
    case shortVowels, longVowels, sukun, shaddah, sunAndMoon, phrases, mixed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .shortVowels: "Short vowels"
        case .longVowels: "Long vowels"
        case .sukun: "Sukūn"
        case .shaddah: "Shaddah"
        case .sunAndMoon: "Sun and moon"
        case .phrases: "Whole phrases"
        case .mixed: "Mixed review"
        }
    }

    public var preview: String {
        switch self {
        case .shortVowels: "One small mark changes the vowel."
        case .longVowels: "An added letter holds the vowel."
        case .sukun: "The consonant stops with no vowel."
        case .shaddah: "The consonant is held, not the vowel."
        case .sunAndMoon: "When al- keeps its l, and when it doesn’t."
        case .phrases: "Everything together in real greetings."
        case .mixed: "A little of each, hardest first."
        }
    }

    public var sample: String {
        switch self {
        case .shortVowels: "سَ"
        case .longVowels: "سَا"
        case .sukun: "مِنْ"
        case .shaddah: "سَّ"
        case .sunAndMoon: "الشَّمْسُ"
        case .phrases: "السَّلَامُ"
        case .mixed: "دَرَّسَ"
        }
    }

    public var units: [UnitID] {
        switch self {
        case .shortVowels: [.shortVowels]
        case .longVowels: [.length]
        case .sukun: [.sukun]
        case .shaddah: [.shaddah]
        case .sunAndMoon: [.sun, .moon]
        case .phrases: [.transfer]
        case .mixed: UnitID.allCases
        }
    }

    public static func containing(_ unit: UnitID) -> Topic {
        allCases.first { $0 != .mixed && $0.units.contains(unit) } ?? .mixed
    }
}
