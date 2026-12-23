import CoreText
import HarakatCore
import SwiftUI

/// A reading as outlines, with the marks apart from the letters so each can be coloured and moved.
public nonisolated struct LetterForm: Equatable {
    public internal(set) var letters = Path()
    public internal(set) var marks = Path()
    public internal(set) var clusters: [ClosedRange<CGFloat>] = []

    public var bounds: CGRect { marks.isEmpty ? letters.boundingRect : letters.boundingRect.union(marks.boundingRect) }
    public var focus: CGPoint {
        let box = marks.isEmpty ? letters.boundingRect : marks.boundingRect
        return CGPoint(x: box.midX, y: box.midY)
    }
}

public enum LetterForms {
    private static var cache: [String: LetterForm] = [:]
    private static var sampleCache: [String: [[InkPoint]]] = [:]
    private static let size: CGFloat = 1000
    private static let sampleGap: CGFloat = 36

    private static let font: CTFont = {
        guard let url = Bundle.main.url(forResource: "HarakatLetters", withExtension: "ttf"),
              let descriptors = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = descriptors.first
        else { return CTFontCreateUIFontForLanguage(.system, size, "ar" as CFString) ?? CTFontCreateWithName("GeezaPro" as CFString, size, nil) }
        return CTFontCreateWithFontDescriptor(first, size, nil)
    }()

    public static func form(_ text: String) -> LetterForm {
        if let known = cache[text] { return known }
        let made = make(text)
        cache[text] = made
        return made
    }

    /// Room for any mark above or below, so a letter stays put while marks come and go.
    public static func roomyBounds(_ text: String) -> CGRect {
        let bare = Arabic.clusters(in: Arabic.withoutMarks(text))
        let above = bare.map { $0.base == " " ? " " : $0.applying(.fathah).applying(.shaddah).text }.joined()
        let below = bare.map { $0.base == " " ? " " : $0.applying(.kasrah).text }.joined()
        return form(above).bounds.union(form(below).bounds)
    }

    /// Points spread evenly over the ink of each letter, to tell tracing from writing next to it.
    public static func samples(_ text: String) -> [[InkPoint]] {
        let bare = Arabic.withoutMarks(text)
        if let known = sampleCache[bare] { return known }
        let form = form(bare)
        let bounds = form.letters.boundingRect
        var made = form.clusters.map { _ in [InkPoint]() }
        for x in stride(from: bounds.minX, through: bounds.maxX, by: sampleGap) {
            guard let index = nearestCluster(to: x, in: form) else { continue }
            for y in stride(from: bounds.minY, through: bounds.maxY, by: sampleGap) where form.letters.contains(CGPoint(x: x, y: y)) {
                made[index].append(InkPoint(x, y))
            }
        }
        sampleCache[bare] = made
        return made
    }

    public static func points(along path: Path) -> [CGPoint] {
        var points: [CGPoint] = []
        path.forEach { element in
            switch element {
            case .move(let to), .line(let to), .quadCurve(let to, _), .curve(let to, _, _): points.append(to)
            case .closeSubpath: break
            }
        }
        return points
    }

    private static func nearestCluster(to x: CGFloat, in form: LetterForm) -> Int? {
        form.clusters.indices.min { distance(from: x, to: form.clusters[$0]) < distance(from: x, to: form.clusters[$1]) }
    }

    private static func distance(from x: CGFloat, to span: ClosedRange<CGFloat>) -> CGFloat {
        max(span.lowerBound - x, x - span.upperBound, 0)
    }

    private struct PlacedGlyph {
        let id: CGGlyph
        let font: CTFont
        let position: CGPoint
    }

    private static func make(_ text: String) -> LetterForm {
        let line = line(text)
        let width = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        var bare: [CGGlyph: Int] = [:]
        for glyph in glyphs(in: Self.line(Arabic.withoutMarks(text))) { bare[glyph.id, default: 0] += 1 }

        var form = LetterForm()
        for glyph in glyphs(in: line) {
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

        var index = 0
        for cluster in Arabic.clusters(in: text) {
            let next = index + cluster.text.utf16.count
            let edges = [index, next].map { CTLineGetOffsetForStringIndex(line, $0, nil) - width }
            form.clusters.append(min(edges[0], edges[1])...max(edges[0], edges[1]))
            index = next
        }
        return form
    }

    private static func line(_ text: String) -> CTLine {
        CTLineCreateWithAttributedString(NSAttributedString(
            string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]
        ))
    }

    private static func glyphs(in line: CTLine) -> [PlacedGlyph] {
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
        return result
    }
}

public nonisolated enum LetterFit {
    public static func transform(from box: CGRect, to rect: CGRect) -> CGAffineTransform {
        guard box.width > 0, box.height > 0 else { return .identity }
        let scale = min(rect.width / box.width, rect.height / box.height)
        return CGAffineTransform(translationX: rect.midX, y: rect.midY)
            .scaledBy(x: scale, y: scale)
            .translatedBy(x: -box.midX, y: -box.midY)
    }
}

public nonisolated struct GlyphShape: Shape {
    public let layoutDirectionBehavior = LayoutDirectionBehavior.fixed
    var outline: Path
    var box: CGRect
    var origin: CGPoint?
    var arrival: CGFloat = 1
    var swell: CGFloat = 1

    public init(outline: Path, box: CGRect, origin: CGPoint? = nil, arrival: CGFloat = 1, swell: CGFloat = 1) {
        self.outline = outline
        self.box = box
        self.origin = origin
        self.arrival = arrival
        self.swell = swell
    }

    public var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGRect.AnimatableData> {
        get { AnimatablePair(AnimatablePair(arrival, swell), box.animatableData) }
        set {
            arrival = newValue.first.first
            swell = newValue.first.second
            box.animatableData = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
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

public nonisolated struct FloodShape: Shape {
    public let layoutDirectionBehavior = LayoutDirectionBehavior.fixed
    var centre: CGPoint
    var progress: CGFloat

    public init(centre: CGPoint, progress: CGFloat) {
        self.centre = centre
        self.progress = progress
    }

    public var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    public func path(in rect: CGRect) -> Path {
        let reach = hypot(max(centre.x - rect.minX, rect.maxX - centre.x), max(centre.y - rect.minY, rect.maxY - centre.y))
        let radius = max(0, reach * progress)
        return Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius, width: radius * 2, height: radius * 2))
    }
}
