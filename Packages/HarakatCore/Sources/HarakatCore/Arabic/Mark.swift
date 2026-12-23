public enum Mark: String, Codable, CaseIterable, Sendable, Identifiable {
    case fathah, kasrah, dammah, sukun, shaddah

    public var id: String { rawValue }

    public var scalar: Unicode.Scalar {
        switch self {
        case .fathah: "\u{064E}"
        case .kasrah: "\u{0650}"
        case .dammah: "\u{064F}"
        case .sukun: "\u{0652}"
        case .shaddah: "\u{0651}"
        }
    }

    public var name: String {
        switch self {
        case .fathah: "fatḥah"
        case .kasrah: "kasrah"
        case .dammah: "ḍammah"
        case .sukun: "sukūn"
        case .shaddah: "shaddah"
        }
    }

    public var effect: String {
        switch self {
        case .fathah: "a short a"
        case .kasrah: "a short i"
        case .dammah: "a short u"
        case .sukun: "no vowel after the letter"
        case .shaddah: "holds the consonant"
        }
    }

    public var isShortVowel: Bool {
        switch self {
        case .fathah, .kasrah, .dammah: true
        case .sukun, .shaddah: false
        }
    }

    public var dottedCirclePreview: String { "\u{25CC}\(scalar)" }
}

public enum LongVowel: String, Codable, CaseIterable, Sendable, Identifiable {
    case alif, ya, waw

    public var id: String { rawValue }

    public var letter: Unicode.Scalar {
        switch self {
        case .alif: "\u{0627}"
        case .ya: "\u{064A}"
        case .waw: "\u{0648}"
        }
    }

    public var name: String {
        switch self {
        case .alif: "alif"
        case .ya: "yāʾ"
        case .waw: "wāw"
        }
    }

    public var effect: String {
        switch self {
        case .alif: "holds a, giving ā"
        case .ya: "holds i, giving ī"
        case .waw: "holds u, giving ū"
        }
    }
}
