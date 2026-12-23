import Foundation

public struct SoundSegment: Equatable, Sendable, Identifiable {
    public enum Role: String, Sendable { case consonant, vowel }

    public let id: Int
    public let role: Role
    public let sound: String
    public let isHeld: Bool

    public var illustrativeMilliseconds: Int {
        switch (role, isHeld) {
        case (.consonant, false): 100
        case (.consonant, true): 200
        case (.vowel, false): 150
        case (.vowel, true): 300
        }
    }

    public var spokenDescription: String {
        switch (role, isHeld) {
        case (.consonant, true): "\(sound), held consonant"
        case (.consonant, false): "\(sound), consonant"
        case (.vowel, true): "\(sound), held vowel"
        case (.vowel, false): "\(sound), short vowel"
        }
    }

    public static func segments(of romanised: String) -> [SoundSegment] {
        var segments: [SoundSegment] = []
        for unit in units(of: romanised) {
            guard let first = unit.first else { continue }
            let isLong = Romanisation.longVowels.contains(first)
            let isVowel = isLong || Romanisation.shortVowels.contains(first)
            if !isVowel, let last = segments.last, last.sound == unit, !last.isHeld {
                segments[segments.count - 1] = SoundSegment(
                    id: last.id, role: .consonant, sound: unit, isHeld: true
                )
            } else {
                let role: Role = isVowel ? .vowel : .consonant
                segments.append(SoundSegment(id: segments.count, role: role, sound: unit, isHeld: isLong))
            }
        }
        return segments
    }

    private static func units(of romanised: String) -> [String] {
        let normalised = romanised.lowercased().precomposedStringWithCanonicalMapping
        let letters = Array(normalised.filter { !$0.isWhitespace && $0 != "-" })
        var units: [String] = []
        var index = 0
        while index < letters.count {
            let pair = index + 1 < letters.count ? String(letters[index...index + 1]) : ""
            if Romanisation.digraphs.contains(pair) {
                units.append(pair)
                index += 2
            } else {
                units.append(String(letters[index]))
                index += 1
            }
        }
        return units
    }
}
