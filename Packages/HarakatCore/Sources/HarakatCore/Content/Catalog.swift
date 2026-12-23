import Foundation

public struct Curriculum: Codable, Equatable, Sendable {
    public let version: Int
    public let items: [LessonItem]
}

public struct Catalog: Sendable {
    public static let firstSet = ["short.s.a", "length.s.a", "double.s.a", "both.s.a", "transfer.b.a"]

    public let version: Int
    public let items: [LessonItem]
    private let byID: [String: LessonItem]

    public init(_ curriculum: Curriculum) throws(ContentReport) {
        let problems = ContentValidator.problems(in: curriculum)
        guard problems.isEmpty else { throw ContentReport(problems: problems) }
        version = curriculum.version
        items = curriculum.items
        byID = Dictionary(uniqueKeysWithValues: curriculum.items.map { ($0.id, $0) })
    }

    public static func bundled() throws -> Catalog {
        guard let url = Bundle.module.url(forResource: "curriculum", withExtension: "json") else {
            throw ContentReport(problems: ["The lesson file is missing from the app."])
        }
        let curriculum = try JSONDecoder().decode(Curriculum.self, from: Data(contentsOf: url))
        return try Catalog(curriculum)
    }

    public subscript(id: String) -> LessonItem? { byID[id] }

    public func items(in topic: Topic) -> [LessonItem] {
        items.filter { topic.units.contains($0.unit) }
    }
}

public struct ContentReport: Error, Equatable, Sendable {
    public let problems: [String]
}

public enum ContentValidator {
    public static func problems(in curriculum: Curriculum) -> [String] {
        var problems: [String] = []
        let ids = curriculum.items.map(\.id)
        let known = Set(ids)
        if known.count != ids.count {
            let repeated = Dictionary(grouping: ids, by: \.self).filter { $0.value.count > 1 }.keys.sorted()
            problems.append("Repeated IDs: \(repeated.joined(separator: ", "))")
        }
        for item in curriculum.items {
            problems += self.problems(in: item, known: known).map { "\(item.id): \($0)" }
        }
        return problems
    }

    private static func problems(in item: LessonItem, known: Set<String>) -> [String] {
        var problems: [String] = []
        if item.choices.count < 2 { problems.append("needs at least two choices") }
        if item.choices.filter(\.isCorrect).count != 1 { problems.append("needs exactly one correct choice") }

        let labels = item.choices.map { choice in
            Arabic.containsArabic(choice.label) ? Arabic.canonical(choice.label) : Romanisation.normalise(choice.label)
        }
        if Set(labels).count != labels.count { problems.append("has choices that read the same") }

        let missingHints = item.choices.filter { !$0.isCorrect && ($0.hint ?? "").isEmpty }.map(\.id)
        if !missingHints.isEmpty { problems.append("has no hint for \(missingHints.joined(separator: ", "))") }

        let accepted = item.accepted.map(Romanisation.normalise)
        if Set(accepted).count != accepted.count { problems.append("repeats an accepted answer") }
        let distractors = Set(item.choices.filter { !$0.isCorrect }.compactMap(\.romanised).map(Romanisation.normalise))
        if !distractors.isDisjoint(with: accepted) { problems.append("accepts one of its own distractors") }
        if item.acceptsTypedReading, !accepted.contains(Romanisation.normalise(item.romanised)) {
            problems.append("does not accept its own reading")
        }

        for text in [item.arabic, item.base, item.contrast?.arabic].compactMap(\.self) + item.choices.compactMap(\.arabic) {
            do throws(Arabic.InputProblem) {
                try Arabic.validate(text)
            } catch {
                problems.append("has unusable Arabic “\(text)”: \(error.guidance)")
            }
        }
        if item.kind == .edit, item.base == nil { problems.append("needs a starting form") }
        if item.kind == .edit || item.kind == .choose {
            if let correct = item.correctChoice?.arabic, !Arabic.matches(correct, item.arabic) {
                problems.append("marks a choice correct that differs from its answer")
            }
        }
        for link in [item.another, item.opposite].compactMap(\.self) where !known.contains(link) || link == item.id {
            problems.append("links to “\(link)”, which it cannot open")
        }
        if item.source.isEmpty { problems.append("has no source note") }
        return problems
    }
}
