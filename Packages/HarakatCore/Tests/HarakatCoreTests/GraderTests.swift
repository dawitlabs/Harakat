import Testing
@testable import HarakatCore

@Suite struct GraderTests {
    let catalog: Catalog

    init() throws { catalog = try Catalog.bundled() }

    @Test func wrongChoiceExplainsItself() throws {
        let item = try #require(catalog["short.s.a"])
        guard case .incorrect(let correction) = Grader.grade(.choice("si"), for: item) else {
            Issue.record("si was accepted")
            return
        }
        #expect(correction.given?.arabic == "سِ")
        #expect(correction.text == "The mark below gives i. Look above the letter.")
    }

    @Test(arguments: ["", "  ", "sa1", "5"])
    func unexpectedTypingGetsGuidanceNotAGrade(text: String) throws {
        let item = try #require(catalog["short.s.a"])
        guard case .needsGuidance = Grader.grade(.typed(text), for: item) else {
            Issue.record("“\(text)” was graded")
            return
        }
    }

    @Test func builtAnswersPointAtTheDifference() throws {
        let item = try #require(catalog["double.darrasa"])
        guard case .incorrect(let correction) = Grader.grade(.built("دَرَّسِ"), for: item) else {
            Issue.record("wrong marks were accepted")
            return
        }
        #expect(correction.text.contains("س") && correction.text.contains("fatḥah"))
    }

    @Test func typedLongVowelsAcceptDoubledLetters() throws {
        let item = try #require(catalog["length.b.aa"])
        #expect(Grader.grade(.typed("baa"), for: item) == .correct)
        #expect(Grader.grade(.typed("ba"), for: item) != .correct)
    }

    @Test func plainLettersAreAcceptedForDottedOnes() throws {
        let item = try #require(catalog["sun.taalib"])
        #expect(Grader.grade(.typed("at-taalibu"), for: item) == .correct)
    }

    @Test func conceptQuestionsAreNotGradedFromTyping() throws {
        let item = try #require(catalog["sun.letter.shiin"])
        guard case .needsGuidance = Grader.grade(.built("ش"), for: item) else {
            Issue.record("a concept question was graded from typed Arabic")
            return
        }
    }
}
