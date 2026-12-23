import Foundation

public struct ArabicCluster: Equatable, Sendable {
    public var base: Unicode.Scalar
    public var marks: [Unicode.Scalar]

    public var text: String {
        var view = String.UnicodeScalarView()
        view.append(base)
        view.append(contentsOf: marks)
        return Arabic.canonical(String(view))
    }
}

public enum Arabic {
    static let marks: ClosedRange<UInt32> = 0x064B...0x0652
    static let daggerAlif: UInt32 = 0x0670
    static let combiningHamzah: ClosedRange<UInt32> = 0x0653...0x0655
    static let letters: [ClosedRange<UInt32>] = [0x0621...0x063A, 0x0641...0x064A, 0x0671...0x0671]
    static let tanwin: Set<UInt32> = [0x064B, 0x064C, 0x064D]

    public static func canonical(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping
    }

    public static func isMark(_ scalar: Unicode.Scalar) -> Bool {
        marks.contains(scalar.value) || scalar.value == daggerAlif || combiningHamzah.contains(scalar.value)
    }

    public static func isLetter(_ scalar: Unicode.Scalar) -> Bool {
        letters.contains { $0.contains(scalar.value) }
    }

    public static func containsArabic(_ text: String) -> Bool {
        text.unicodeScalars.contains { isLetter($0) || isMark($0) }
    }

    public static func matches(_ lhs: String, _ rhs: String) -> Bool {
        let left = canonical(lhs.trimmingCharacters(in: .whitespacesAndNewlines))
        let right = canonical(rhs.trimmingCharacters(in: .whitespacesAndNewlines))
        return left.unicodeScalars.elementsEqual(right.unicodeScalars)
    }

    public static func clusters(in text: String) -> [ArabicCluster] {
        var result: [ArabicCluster] = []
        for scalar in canonical(text).unicodeScalars {
            if isMark(scalar), !result.isEmpty {
                result[result.count - 1].marks.append(scalar)
            } else {
                result.append(ArabicCluster(base: scalar, marks: []))
            }
        }
        return result
    }

    public static func text(from clusters: [ArabicCluster]) -> String {
        canonical(clusters.map(\.text).joined())
    }

    public static func withoutMarks(_ text: String) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: canonical(text).unicodeScalars.filter { !isMark($0) })
        return String(view)
    }

    public enum InputProblem: Error, Equatable, Sendable {
        case empty
        case unsupported(String)
        case strayMark

        public var guidance: String {
            switch self {
            case .empty:
                "Add a letter first, then its marks."
            case .unsupported(let symbol):
                "“\(symbol)” is not an Arabic letter or vowel mark. Remove it and try again."
            case .strayMark:
                "A mark needs a letter to sit on. Add the letter first."
            }
        }
    }

    public static func validate(_ text: String) throws(InputProblem) {
        let trimmed = canonical(text.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !trimmed.isEmpty else { throw .empty }
        var previousAcceptsMark = false
        for scalar in trimmed.unicodeScalars {
            if isMark(scalar) {
                guard previousAcceptsMark else { throw .strayMark }
            } else if isLetter(scalar) {
                previousAcceptsMark = true
            } else if scalar == " " {
                previousAcceptsMark = false
            } else {
                throw .unsupported(String(scalar))
            }
        }
    }
}

extension ArabicCluster {
    public func has(_ mark: Mark) -> Bool { marks.contains(mark.scalar) }

    public func applying(_ mark: Mark) -> ArabicCluster {
        var next = self
        switch mark {
        case .shaddah:
            guard !has(.shaddah) else { return self }
            next.marks.removeAll { $0 == Mark.sukun.scalar }
            next.marks.append(mark.scalar)
        case .sukun:
            next.marks.removeAll { Self.isVowelOrSukun($0) || $0 == Mark.shaddah.scalar }
            next.marks.append(mark.scalar)
        case .fathah, .kasrah, .dammah:
            next.marks.removeAll(where: Self.isVowelOrSukun)
            next.marks.append(mark.scalar)
        }
        return next
    }

    public func removing(_ mark: Mark) -> ArabicCluster {
        var next = self
        next.marks.removeAll { $0 == mark.scalar }
        return next
    }

    private static func isVowelOrSukun(_ scalar: Unicode.Scalar) -> Bool {
        let replaced: Set<Unicode.Scalar> = [
            Mark.fathah.scalar, Mark.kasrah.scalar, Mark.dammah.scalar, Mark.sukun.scalar,
        ]
        return replaced.contains(scalar) || Arabic.tanwin.contains(scalar.value)
    }
}
