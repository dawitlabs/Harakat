import Foundation

public enum UnitID: String, Codable, CaseIterable, Sendable {
    case shortVowels, length, sukun, shaddah, sun, moon, transfer
}

public enum ReviewStatus: String, Codable, Sendable {
    case unreviewed, reviewed
}

public struct Reading: Codable, Equatable, Hashable, Sendable {
    public let arabic: String
    public let romanised: String
    public let meaning: String?

    public init(arabic: String, romanised: String, meaning: String? = nil) {
        self.arabic = arabic
        self.romanised = romanised
        self.meaning = meaning
    }

    public var segments: [SoundSegment] { SoundSegment.segments(of: romanised) }
}

public struct Choice: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let arabic: String?
    public let romanised: String?
    public let isCorrect: Bool
    public let hint: String?

    public var reading: Reading? {
        guard let arabic, let romanised else { return nil }
        return Reading(arabic: arabic, romanised: romanised)
    }
}

public struct LessonItem: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case read, choose, edit, concept
    }

    public let id: String
    public let unit: UnitID
    public let kind: Kind
    public let prompt: String
    public let base: String?
    public let arabic: String
    public let romanised: String
    public let meaning: String?
    public let isFragment: Bool
    public let choices: [Choice]
    public let accepted: [String]
    public let praise: String
    public let why: String
    public let leadIn: String?
    public let contrast: Reading?
    public let another: String?
    public let opposite: String?
    public let audio: [String]
    public let source: String
    public let review: ReviewStatus

    public var reading: Reading { Reading(arabic: arabic, romanised: romanised, meaning: meaning) }
    public var correctChoice: Choice? { choices.first(where: \.isCorrect) }

    public var displayedArabic: String? {
        switch kind {
        case .read, .concept: arabic
        case .edit: base
        case .choose: nil
        }
    }

    public var acceptsBuiltAnswer: Bool { kind != .concept }
    public var acceptsTypedReading: Bool { kind == .read }

    public var buildStart: String { base ?? Arabic.withoutMarks(arabic) }
}
