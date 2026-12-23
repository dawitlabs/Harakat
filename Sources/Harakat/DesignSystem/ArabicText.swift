import HarakatCore
import HarakatShared
import SwiftUI

/// Marked Arabic with its marks in colour. For lessons and words, on one line.
struct ArabicText: View {
    private let text: String
    private let maxWidth: CGFloat
    private let mark: Color
    @ScaledMetric private var size: CGFloat

    private static let line = (top: CGFloat(-1050), height: CGFloat(1600))

    init(
        _ text: String, size: CGFloat = 24, maxWidth: CGFloat = 220, mark: Color = .harakatAccent,
        relativeTo style: Font.TextStyle = .body
    ) {
        self.text = text
        self.maxWidth = maxWidth
        self.mark = mark
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    var body: some View {
        let form = LetterForms.form(text)
        let bounds = form.bounds
        let box = CGRect(x: bounds.minX, y: Self.line.top, width: max(bounds.width, 1), height: Self.line.height).union(bounds)
        let scale = min(size / 1000, maxWidth / box.width)

        ZStack {
            GlyphShape(outline: form.letters, box: box).fill(.foreground)
            GlyphShape(outline: form.marks, box: box).fill(mark)
        }
        .frame(width: box.width * scale, height: box.height * scale)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: SpokenForm.describe(text)))
    }
}

/// Arabic someone typed or imported. It can be any length, so it wraps and can be selected.
struct ArabicParagraph: View {
    let text: String
    @ScaledMetric(relativeTo: .title2) private var size: CGFloat = 26

    var body: some View {
        Text(tagged)
            .font(.system(size: size))
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, size * 0.14)
            .environment(\.layoutDirection, .rightToLeft)
    }

    private var tagged: AttributedString {
        var value = AttributedString(text)
        value.languageIdentifier = "ar"
        return value
    }
}

struct ReadingLine: View {
    let reading: Reading
    var showsRomanisation = true
    var size: CGFloat = 34

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ArabicText(reading.arabic, size: size)
            if showsRomanisation {
                Text(verbatim: reading.romanised).font(.body)
            }
            if let meaning = reading.meaning {
                Text(verbatim: meaning).font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }
}
