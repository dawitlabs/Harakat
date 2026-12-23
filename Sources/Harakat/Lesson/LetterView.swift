import HarakatCore
import HarakatShared
import SwiftUI

struct LetterView: View {
    let text: String
    var attempt: String?
    var isTrying = false
    var neighbours: [String] = []
    var ink = Color.ink
    var mark = Color.mark
    var active: SoundSegment.Role?
    var isNudged = false
    var isRoomy = false

    var body: some View {
        let home = LetterForms.form(text)
        let other = LetterForms.form(attempt ?? text)
        let box = isRoomy ? LetterForms.roomyBounds(text) : Self.box(for: text, neighbours: neighbours)
        let keepsLetters = home.letters == other.letters

        ZStack {
            GlyphShape(outline: home.letters, box: box, swell: active == .consonant ? 1.05 : 1)
                .fill(ink)
                .opacity(isTrying && !keepsLetters ? 0 : 1)
            GlyphShape(outline: home.marks, box: box, swell: active == .vowel || isNudged ? 1.4 : 1)
                .fill(mark)
                .opacity(isTrying ? (keepsLetters ? 0.2 : 0) : 1)
            GlyphShape(outline: other.letters, box: box)
                .fill(ink)
                .opacity(isTrying && !keepsLetters ? 1 : 0)
            GlyphShape(outline: other.marks, box: box, origin: home.focus, arrival: isTrying ? 1 : 0)
                .fill(mark)
                .opacity(isTrying ? 1 : 0)
        }
        .contentShape(.rect)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: SpokenForm.describe(text)))
        .accessibilityAddTraits(.isImage)
    }

    static func box(for text: String, neighbours: [String]) -> CGRect {
        neighbours.reduce(LetterForms.form(text).bounds) { $0.union(LetterForms.form($1).bounds) }
    }
}
