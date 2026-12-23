import Foundation
import Testing
@testable import HarakatCore

@Suite struct ArabicTests {
    static let distinctForms = ["سَ", "سَا", "سَّ", "سَّا", "سِ", "سُ", "سْ", "س", "بَ", "تَ", "أَ", "اَ"]

    @Test func formsThatLookAlikeNeverMatch() {
        for (index, left) in Self.distinctForms.enumerated() {
            for right in Self.distinctForms.dropFirst(index + 1) {
                #expect(!Arabic.matches(left, right), "\(left) matched \(right)")
            }
        }
    }

    @Test func markOrderDoesNotMatter() {
        let vowelFirst = "\u{0633}\u{064E}\u{0651}"
        let shaddahFirst = "\u{0633}\u{0651}\u{064E}"
        #expect(Arabic.matches(vowelFirst, shaddahFirst))
        #expect(Arabic.clusters(in: vowelFirst) == Arabic.clusters(in: shaddahFirst))
    }

    @Test func exteriorSpacesAreIgnored() {
        #expect(Arabic.matches("  سَ \n", "سَ"))
    }

    @Test func aVowelReplacesTheOldOneAndKeepsShaddah() throws {
        let cluster = try #require(Arabic.clusters(in: "سَّ").first)
        #expect(Arabic.matches(cluster.applying(.kasrah).text, "سِّ"))
        #expect(Arabic.matches(cluster.removing(.shaddah).text, "سَ"))
        #expect(Arabic.matches(cluster.applying(.sukun).text, "سْ"))
    }

    @Test(arguments: [
        ("", Arabic.InputProblem.empty), ("   ", .empty), ("sa", .unsupported("s")),
        ("سَ!", .unsupported("!")), ("سَ٣", .unsupported("٣")), ("\u{064E}س", .strayMark), ("س \u{064E}", .strayMark),
    ])
    func unusableInputIsExplained(text: String, expected: Arabic.InputProblem) {
        #expect(throws: expected) { try Arabic.validate(text) }
    }

    @Test func editorUndoesClearsAndPastes() {
        var editor = MarkEditor(text: "س")
        editor.apply(.fathah)
        editor.apply(.shaddah)
        #expect(Arabic.matches(editor.text, "سَّ"))
        editor.insert(.alif)
        #expect(Arabic.matches(editor.text, "سَّا"))
        editor.undo()
        editor.remove(.shaddah)
        #expect(Arabic.matches(editor.text, "سَ"))
        editor.clear()
        #expect(editor.isEmpty && editor.selection == nil)
        editor.apply(.fathah)
        #expect(editor.isEmpty)
        editor.undo()
        #expect(Arabic.matches(editor.text, "سَ"))
        editor.replace(with: "دَرَّسَ")
        #expect(editor.clusters.count == 3 && editor.selection == 2)
        editor.select(1)
        editor.toggle(.shaddah)
        #expect(Arabic.matches(editor.text, "دَرَسَ"))
        editor.deleteBackward()
        #expect(Arabic.matches(editor.text, "دَسَ"))
    }

    @Test func aWordToMarkStartsOnItsFirstLetter() {
        var editor = MarkEditor(startingFrom: "درس")
        editor.apply(.fathah)
        #expect(Arabic.matches(editor.text, "دَرس") && editor.selection == 0)
        #expect(MarkEditor(startingFrom: "").selection == nil)
    }

    @Test func droppingAMarkChangesOnlyTheLetterUnderIt() {
        var editor = MarkEditor(text: "درس")
        editor.place(.shaddah, on: 1)
        editor.place(.fathah, on: 1)
        #expect(Arabic.matches(editor.text, "درَّس") && editor.selection == 1)
        editor.place(.alif, after: 0)
        #expect(Arabic.matches(editor.text, "دارَّس") && editor.selection == 1)
        editor.undo()
        editor.place(.kasrah, on: 7)
        #expect(Arabic.matches(editor.text, "درِّس"))
    }

    @Test(arguments: [("saa", "sā"), ("SII", "sī"), ("as salaamu", "as-salāmu"), ("'alaykum", "ʿalaykum")])
    func romanisationAcceptsTypedForms(typed: String, stored: String) {
        #expect(Romanisation.normalise(typed) == Romanisation.normalise(stored))
    }

    @Test func spokenDescriptionsNameTheMarksWithoutTheReading() {
        #expect(SpokenForm.describe("سَ") == "sīn with a stroke above")
        #expect(SpokenForm.describe("سَّا") == "sīn with a small w shape and a stroke above, alif")
        #expect(SpokenForm.describe("مِنْ") == "mīm with a stroke below, nūn with a small circle above")
    }

    @Test func rhythmHoldsOnlyWhatIsHeld() {
        func shape(_ text: String) -> [String] {
            SoundSegment.segments(of: text).map { "\($0.sound)\($0.isHeld ? "+" : "")\($0.illustrativeMilliseconds)" }
        }
        #expect(shape("sa") == ["s100", "a150"])
        #expect(shape("sā") == ["s100", "ā+300"])
        #expect(shape("ssa") == ["s+200", "a150"])
        #expect(shape("ssā") == ["s+200", "ā+300"])
        #expect(shape("darrasa") == ["d100", "a150", "r+200", "a150", "s100", "a150"])
        #expect(shape("ash-shamsu").prefix(3) == ["a150", "sh+200", "a150"])
    }
}
