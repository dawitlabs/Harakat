import CoreText
import HarakatCore
import SwiftUI

/// A reading as outlines, with the marks apart from the letters so each can be coloured and moved.
nonisolated struct LetterForm: Equatable {
    var letters = Path()
    var marks = Path()

    var bounds: CGRect { letters.boundingRect.union(marks.isEmpty ? letters.boundingRect : marks.boundingRect) }
    var focus: CGPoint {
        let box = marks.isEmpty ? letters.boundingRect : marks.boundingRect
        return CGPoint(x: box.midX, y: box.midY)
    }
}

enum LetterForms {
    private static var cache: [String: LetterForm] = [:]
    private static let size: CGFloat = 1000

    private static let font: CTFont = {
        guard let url = Bundle.main.url(forResource: "HarakatLetters", withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = descriptors.first
        else { return CTFontCreateUIFontForLanguage(.system, size, "ar" as CFString) ?? CTFontCreateWithName("GeezaPro" as CFString, size, nil) }
        return CTFontCreateWithFontDescriptor(first, size, nil)
    }()

    static func form(_ text: String) -> LetterForm {
        if let known = cache[text] { return known }
        let made = make(text)
        cache[text] = made
        return made
    }

    private struct PlacedGlyph {
        let id: CGGlyph
        let font: CTFont
        let position: CGPoint
    }

    private static func make(_ text: String) -> LetterForm {
        let (placed, width) = glyphs(in: text)
        var bare: [CGGlyph: Int] = [:]
        for glyph in glyphs(in: Arabic.withoutMarks(text)).0 { bare[glyph.id, default: 0] += 1 }

        var form = LetterForm()
        for glyph in placed {
            // Right edges line up, so adding a letter on the left never moves the ones before it.
            var place = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: glyph.position.x - width, ty: -glyph.position.y)
            guard let outline = CTFontCreatePathForGlyph(glyph.font, glyph.id, &place) else { continue }
            if let count = bare[glyph.id], count > 0 {
                bare[glyph.id] = count - 1
                form.letters.addPath(Path(outline))
            } else {
                form.marks.addPath(Path(outline))
            }
        }
        return form
    }

    private static func glyphs(in text: String) -> ([PlacedGlyph], CGFloat) {
        let attributed = NSAttributedString(
            string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
        )
        let line = CTLineCreateWithAttributedString(attributed)
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        var result: [PlacedGlyph] = []
        for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
            let count = CTRunGetGlyphCount(run)
            var ids = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &ids)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            let attributes = CTRunGetAttributes(run) as NSDictionary
            let used = attributes[kCTFontAttributeName as String].map { $0 as! CTFont } ?? font
            for index in 0..<count {
                result.append(PlacedGlyph(id: ids[index], font: used, position: positions[index]))
            }
        }
        return (result, width)
    }
}

nonisolated enum LetterFit {
    static func transform(from box: CGRect, to rect: CGRect) -> CGAffineTransform {
        guard box.width > 0, box.height > 0 else { return .identity }
        let scale = min(rect.width / box.width, rect.height / box.height)
        return CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -box.midX, y: -box.midY)
    }
}

nonisolated struct GlyphShape: Shape {
    var outline: Path
    var box: CGRect
    var origin: CGPoint?
    var arrival: CGFloat = 1
    var swell: CGFloat = 1

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(arrival, swell) }
        set {
            arrival = newValue.first
            swell = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        guard !outline.isEmpty else { return Path() }
        let own = outline.boundingRect
        var shift = CGSize.zero
        if let origin {
            shift = CGSize(width: (origin.x - own.midX) * (1 - arrival), height: (origin.y - own.midY) * (1 - arrival))
        }
        let place = CGAffineTransform(translationX: own.midX + shift.width, y: own.midY + shift.height)
            .scaledBy(x: swell, y: swell)
            .translatedBy(x: -own.midX, y: -own.midY)
        return outline.applying(place).applying(LetterFit.transform(from: box, to: rect))
    }
}

nonisolated struct FloodShape: Shape {
    var centre: CGPoint
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let reach = hypot(max(centre.x - rect.minX, rect.maxX - centre.x), max(centre.y - rect.minY, rect.maxY - centre.y))
        let radius = max(0, reach * progress)
        return Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }
}
