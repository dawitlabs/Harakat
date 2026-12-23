/// Where the printed letters are, so a stroke can be tied to the letter it was written on.
public struct WritingGround: Equatable, Sendable {
    public struct Letter: Equatable, Sendable {
        public let index: Int
        public let left: Double
        public let right: Double
        public let top: Double
        public let bottom: Double
        /// The height of a shaddah already on the letter. A short line written under it is a kasrah.
        public let shaddah: Double?

        public init(index: Int, left: Double, right: Double, top: Double, bottom: Double, shaddah: Double? = nil) {
            self.index = index
            self.left = left
            self.right = right
            self.top = top
            self.bottom = bottom
            self.shaddah = shaddah
        }

        func gap(to x: Double) -> Double { max(left - x, x - right, 0) }
    }

    public let letters: [Letter]
    /// The last letter of the text, when there is room to write a long vowel after it.
    public let openEnd: Int?

    public init(letters: [Letter], openEnd: Int? = nil) {
        self.letters = letters
        self.openEnd = openEnd
    }
}

public enum Handwriting {
    public enum Written: Hashable, Sendable {
        case mark(Mark, on: Int)
        case vowel(LongVowel, after: Int)
        case belongsAbove(Mark)
        case tooSmall
        case unclear
    }

    static let smallest = 55.0
    private static let alifHeight = 300.0
    private static let vowelSize = 260.0

    public static func read(_ stroke: InkStroke, on ground: WritingGround) -> Written {
        guard max(stroke.width, stroke.height) >= smallest else { return .tooSmall }
        let middle = stroke.middle
        guard let letter = ground.letters.min(by: { $0.gap(to: middle.x) < $1.gap(to: middle.x) }) else { return .unclear }
        if letter.index == ground.openEnd, let vowel = longVowel(stroke, after: letter) {
            return .vowel(vowel, after: letter.index)
        }

        let isAbove = middle.y < (letter.top + letter.bottom) / 2
        switch StrokeShape.read(stroke) {
        case .line:
            let isUnderShaddah = letter.shaddah.map { middle.y > $0 } ?? false
            return .mark(isAbove && !isUnderShaddah ? .fathah : .kasrah, on: letter.index)
        case .circle: return isAbove ? .mark(.sukun, on: letter.index) : .belongsAbove(.sukun)
        case .curl: return isAbove ? .mark(.dammah, on: letter.index) : .belongsAbove(.dammah)
        case .doubleHump: return isAbove ? .mark(.shaddah, on: letter.index) : .belongsAbove(.shaddah)
        case .bowl, nil: return .unclear
        }
    }

    /// Dammah is a small wāw, so size and place tell them apart.
    private static func longVowel(_ stroke: InkStroke, after letter: WritingGround.Letter) -> LongVowel? {
        if stroke.height >= alifHeight, stroke.height > stroke.width * 1.3, stroke.maxY > letter.top {
            let lower = stroke.points.max { $0.y < $1.y }
            let upper = stroke.points.min { $0.y < $1.y }
            if let lower, let upper, lower.distance(to: upper) >= stroke.length * 0.7 { return .alif }
        }
        guard stroke.middle.x < letter.left, stroke.maxY > letter.top,
              stroke.middle.y > letter.top - vowelSize / 2, max(stroke.width, stroke.height) >= vowelSize
        else { return nil }
        return switch StrokeShape.read(stroke) {
        case .curl: .waw
        case .bowl: .ya
        default: nil
        }
    }
}

/// Splits a text into stretches a finger has room to write on.
public enum WritingPages {
    public static let mostLetters = 4

    public static func pages(of text: String) -> [Range<Int>] {
        let clusters = Arabic.clusters(in: text)
        var pages: [Range<Int>] = []
        var start = 0
        for index in 0...clusters.count where index == clusters.count || clusters[index].base == " " {
            pages += split(start..<index)
            start = index + 1
        }
        return pages
    }

    private static func split(_ word: Range<Int>) -> [Range<Int>] {
        guard !word.isEmpty else { return [] }
        let count = (word.count + mostLetters - 1) / mostLetters
        return (0..<count).map { part in
            let from = word.lowerBound + (part * word.count + count - 1) / count
            let to = word.lowerBound + ((part + 1) * word.count + count - 1) / count
            return from..<to
        }
    }
}
