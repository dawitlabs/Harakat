import Foundation
import Testing
@testable import HarakatCore

@Suite struct ContentTests {
    let catalog: Catalog

    init() throws { catalog = try Catalog.bundled() }

    @Test func everyUnitHasTenItems() {
        for unit in UnitID.allCases {
            #expect(catalog.items.filter { $0.unit == unit }.count >= 10, "\(unit)")
        }
    }

    @Test func firstSetIsTheAgreedFive() throws {
        let expected = [
            ("short.s.a", "سَ", "sa"), ("length.s.a", "سَا", "Add alif"), ("double.s.a", "سَّ", "ssa"),
            ("both.s.a", "سَّا", "Add both"), ("transfer.b.a", "بَ", "ba"),
        ]
        #expect(Catalog.firstSet == expected.map(\.0))
        for (id, arabic, answer) in expected {
            let item = try #require(catalog[id])
            #expect(Arabic.matches(item.arabic, arabic))
            #expect(item.correctChoice?.label == answer)
        }
    }

    @Test func nothingClaimsReviewThatHasNotHappened() {
        #expect(catalog.items.allSatisfy { $0.review == .unreviewed && $0.audio.isEmpty })
    }

    @Test func everyCorrectAnswerPassesAndEveryDistractorFails() {
        for item in catalog.items {
            for choice in item.choices {
                let verdict = Grader.grade(.choice(choice.id), for: item)
                #expect((verdict == .correct) == choice.isCorrect, "\(item.id) \(choice.id)")
                if let arabic = choice.arabic, item.acceptsBuiltAnswer {
                    #expect((Grader.grade(.built(arabic), for: item) == .correct) == choice.isCorrect, "\(item.id) \(arabic)")
                }
                if let romanised = choice.romanised, item.acceptsTypedReading {
                    #expect((Grader.grade(.typed(romanised), for: item) == .correct) == choice.isCorrect, "\(item.id) \(romanised)")
                }
            }
        }
    }

    @Test func validatorCatchesBrokenContent() throws {
        let item = try #require(catalog["short.s.a"])
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? [String: Any])
        json["accepted"] = ["sa", "SA"]
        json["another"] = "missing"
        json["arabic"] = "sa"
        let broken = try JSONDecoder().decode(LessonItem.self, from: JSONSerialization.data(withJSONObject: json))
        let problems = ContentValidator.problems(in: Curriculum(version: 1, items: [broken, broken]))
        for expected in ["Repeated IDs", "repeats an accepted answer", "links to “missing”", "unusable Arabic"] {
            #expect(problems.contains { $0.contains(expected) }, "\(expected)")
        }
    }

    @Test func letterFamiliesMatchTheBrief() {
        let sun = LetterChart.letters.filter { $0.family == .sun }.map(\.character).joined()
        let moon = LetterChart.letters.filter { $0.family == .moon }.map(\.character).joined()
        #expect(sun == "تثدذرزسشصضطظلن")
        #expect(moon == "ابجحخعغفقكمهوي")
    }

    @Test func searchKeepsVowelDifferencesApart() throws {
        let index = SearchIndex(catalog: catalog)
        let unmarked = index.search("كتب")
        #expect(Set(unmarked.map(\.id)).isSuperset(of: ["short.kataba", "short.kutiba"]))
        #expect(index.search("كُتِبَ").first?.id == "short.kutiba")
        #expect(index.search("darrasa").first?.id == "double.darrasa")
        #expect(index.search("he studied").first?.id == "double.darasa")
        #expect(index.search("sun and moon").contains { $0.field == .title })
        #expect(index.search("zzz").isEmpty && index.search("  ").isEmpty)
        #expect(index.search("darrasa", within: ["short.s.a"]).isEmpty)
    }

    @Test func plainLettersFindDottedOnesAndMarkTheMatch() throws {
        let index = SearchIndex(catalog: catalog)
        #expect(index.search("salam").contains { $0.item.arabic == "السَّلَامُ" })
        let match = try #require(SearchIndex.highlight("salam", in: "as-salāmu"))
        #expect("as-salāmu"[match] == "salām")
        #expect(SearchIndex.highlight("kitab", in: "as-salāmu") == nil)
    }

    @Test func importedTextKeepsUnknownWordsApart() {
        let words = TextImport.words(in: "Hello دَرَّسَ، بيت دَرَّسَ 12", catalog: catalog)
        #expect(words.map(\.isKnown) == [true, false])
    }
}
