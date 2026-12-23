import Foundation

public struct Attempt: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let sessionID: UUID
    public let stepID: UUID
    public let itemID: String
    public let date: Date
    public let submission: Submission
    public let isCorrect: Bool
    public let isFirstTry: Bool
    public let isScored: Bool
}

public struct Step: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, Sendable { case scored, recheck, again }
    public enum Result: String, Codable, Sendable { case open, firstTry, corrected, unfinished }

    public let id: UUID
    public let itemID: String
    public let kind: Kind
    public var result: Result
    public var tries: Int
    public var hintShown: Bool
}

public struct Entry: Codable, Equatable, Identifiable, Sendable {
    public enum Content: Codable, Equatable, Sendable {
        case prompt(itemID: String, kind: Step.Kind)
        case answer(text: String, isArabic: Bool)
        case praise(itemID: String)
        case correction(itemID: String, Correction)
        case reveal(itemID: String)
        case note(title: String, body: String, itemID: String?)
        case skipped(itemID: String)
    }

    public let id: UUID
    public let stepID: UUID
    public let content: Content
}

public struct Draft: Codable, Equatable, Sendable {
    public enum Mode: String, Codable, Sendable {
        case choices, typing, building, writing

        /// Building and writing both make the answer out of marks, and share one draft.
        public var makesMarks: Bool { self == .building || self == .writing }
    }

    public var mode: Mode
    public var typed: String
    public var editor: MarkEditor

    public init(mode: Mode = .choices, typed: String = "", editor: MarkEditor = MarkEditor()) {
        self.mode = mode
        self.typed = typed
        self.editor = editor
    }
}

public struct PracticeSummary: Equatable, Sendable {
    public let firstTry: Int
    public let corrected: Int
    public let unfinished: Int

    public var sentence: String {
        var parts = ["\(firstTry) right away", "\(corrected) after practice"]
        if unfinished > 0 { parts.append("\(unfinished) unfinished") }
        return parts.joined(separator: " · ")
    }
}

public struct PracticeSession: Codable, Equatable, Identifiable, Sendable {
    public enum Phase: String, Codable, Sendable { case prompt, feedback, retry, reveal, complete }

    public let id: UUID
    public var title: String
    public let topic: Topic
    public let isPrivate: Bool
    public let createdAt: Date
    public internal(set) var updatedAt: Date
    public var isPinned = false
    public var isArchived = false
    public internal(set) var steps: [Step]
    public internal(set) var currentIndex = 0
    public internal(set) var phase: Phase = .prompt
    public internal(set) var transcript: [Entry] = []
    public internal(set) var submissionIDs: Set<UUID> = []
    public var draft = Draft()

    public var currentStep: Step? { steps.indices.contains(currentIndex) ? steps[currentIndex] : nil }
    public var scoredSteps: [Step] { steps.filter { $0.kind == .scored } }
    public var isComplete: Bool { phase == .complete }
    public var hasAnswers: Bool { !submissionIDs.isEmpty }
    public var isUntouched: Bool {
        !hasAnswers && currentIndex == 0 && draft.typed.isEmpty && !draft.editor.canUndo
    }

    public var progressLabel: String {
        let total = scoredSteps.count
        let reached = steps.prefix(currentIndex + 1).filter { $0.kind == .scored }.count
        return "\(max(1, min(reached, total))) of \(total)"
    }

    public var summary: PracticeSummary {
        let scored = scoredSteps
        return PracticeSummary(
            firstTry: scored.filter { $0.result == .firstTry }.count,
            corrected: scored.filter { $0.result == .corrected }.count,
            unfinished: scored.filter { $0.result == .open || $0.result == .unfinished }.count
        )
    }

    public var troublesomeItem: String? {
        let scored = scoredSteps
        return (scored.first { $0.result == .unfinished } ?? scored.first { $0.result == .corrected })?.itemID
    }
}
