import Foundation

public enum Submission: Codable, Equatable, Sendable {
    case choice(String)
    case typed(String)
    case built(String)
}

public enum Verdict: Equatable, Sendable {
    case correct
    case incorrect(Correction)
    case needsGuidance(String)
}

public struct Correction: Codable, Equatable, Sendable {
    public let given: Reading?
    public let text: String
}

public enum Grader {
    public static func grade(_ submission: Submission, for item: LessonItem) -> Verdict {
        switch submission {
        case .choice(let id): gradeChoice(id, for: item)
        case .typed(let text): gradeTyped(text, for: item)
        case .built(let text): gradeArabic(text, for: item)
        }
    }

    private static func gradeChoice(_ id: String, for item: LessonItem) -> Verdict {
        guard let choice = item.choices.first(where: { $0.id == id }) else {
            return .needsGuidance("Pick one of the choices shown.")
        }
        return choice.isCorrect ? .correct : .incorrect(correction(for: choice))
    }

    private static func gradeTyped(_ text: String, for item: LessonItem) -> Verdict {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .needsGuidance("Type your answer first.") }
        guard !Arabic.containsArabic(trimmed) else { return gradeArabic(trimmed, for: item) }

        guard item.acceptsTypedReading else {
            return .needsGuidance("This one needs Arabic. Build it with marks or use an Arabic keyboard.")
        }
        guard trimmed.allSatisfy({ $0.isLetter || $0.isWhitespace || "-'‘’`ʿʾ".contains($0) }) else {
            return .needsGuidance("Use letters only, like sa or saa.")
        }
        let answer = Romanisation.normalise(trimmed)
        if item.accepted.contains(where: { Romanisation.normalise($0) == answer }) { return .correct }
        let match = item.choices.first { choice in
            !choice.isCorrect && choice.romanised.map(Romanisation.normalise) == answer
        }
        if let match { return .incorrect(correction(for: match)) }
        return .incorrect(Correction(given: nil, text: "This is \(item.romanised), not \(trimmed). \(item.why)"))
    }

    private static func gradeArabic(_ text: String, for item: LessonItem) -> Verdict {
        guard item.acceptsBuiltAnswer else { return .needsGuidance("Pick one of the choices shown.") }
        do throws(Arabic.InputProblem) {
            try Arabic.validate(text)
        } catch {
            return .needsGuidance(error.guidance)
        }
        if Arabic.matches(text, item.arabic) { return .correct }
        if let match = item.choices.first(where: { !$0.isCorrect && $0.arabic.map { Arabic.matches($0, text) } == true }) {
            return .incorrect(correction(for: match))
        }
        return .incorrect(Correction(given: nil, text: MarkDifference.explain(built: text, target: item.arabic)))
    }

    private static func correction(for choice: Choice) -> Correction {
        Correction(given: choice.reading, text: choice.hint ?? "")
    }
}

enum MarkDifference {
    static func explain(built: String, target: String) -> String {
        let given = Arabic.clusters(in: built.trimmingCharacters(in: .whitespacesAndNewlines))
        let wanted = Arabic.clusters(in: target)
        guard given.map(\.base) == wanted.map(\.base) else {
            return given.count < wanted.count
                ? "A letter is missing. Compare the letters first, then the marks."
                : "The letters differ. Compare the letters first, then the marks."
        }
        for (mine, theirs) in zip(given, wanted) where mine != theirs {
            let letter = String(theirs.base)
            for mark in Mark.allCases {
                if theirs.has(mark), !mine.has(mark) {
                    return "Look at \(letter). It still needs \(mark.name), \(mark.effect)."
                }
                if mine.has(mark), !theirs.has(mark) {
                    return "Look at \(letter). \(mark.name.prefix(1).uppercased() + mark.name.dropFirst()) gives \(mark.effect), which isn’t in this sound."
                }
            }
            return "Look at the marks on \(letter)."
        }
        return "Compare each letter and its marks once more."
    }
}
