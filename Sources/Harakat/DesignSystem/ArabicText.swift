import HarakatCore
import SwiftUI

struct ArabicText: View {
    private let text: String
    private let weight: Font.Weight
    @ScaledMetric private var size: CGFloat

    init(_ text: String, size: CGFloat = 24, weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) {
        self.text = text
        self.weight = weight
        _size = ScaledMetric(wrappedValue: size, relativeTo: style)
    }

    var body: some View {
        Text(tagged)
            .font(.system(size: size, weight: weight))
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, size * 0.14)
            .environment(\.layoutDirection, .rightToLeft)
            .accessibilityLabel(Text(verbatim: SpokenForm.describe(text)))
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
    var size: CGFloat = 30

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
