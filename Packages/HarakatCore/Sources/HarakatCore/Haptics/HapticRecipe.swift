import Foundation

public struct HapticRecipe: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var pattern: HapticPattern
    public var note: String
    public var isFactory: Bool

    public init(id: String = UUID().uuidString, name: String, pattern: HapticPattern, note: String = "", isFactory: Bool = false) {
        self.id = id
        self.name = name
        self.pattern = pattern
        self.note = note
        self.isFactory = isFactory
    }

    public func duplicated() -> HapticRecipe {
        HapticRecipe(name: "\(name) copy", pattern: pattern, note: note)
    }
}

public enum FactoryRecipes {
    public static let all: [HapticRecipe] = [
        make("feather", "Feather", "Barely there.", [.tap(0.08, 0.15)]),
        make("pencil", "Pencil", "A light, dry tick.", [.tap(0.32, 0.92)]),
        make("cushion", "Cushion", "Round, with soft edges.", [.sustained(for: 0.18, 0.48, 0.08, attack: 0.4, release: 0.4)]),
        make("snap", "Snap", "Firm and crisp.", [.tap(0.76, 0.95)]),
        make("fullImpact", "Full impact", "The strongest tap an app can request.", [.tap(1, 0.85)]),
        make(
            "fullSustain", "Full sustain", "The strongest hold an app can request.",
            [.sustained(for: 0.35, 1, 0.5)],
            [HapticCurve(.intensityMultiplier, points: [.init(0, 0), .init(0.03, 1), .init(0.32, 1), .init(0.35, 0)])]
        ),
        make("heartbeat", "Heartbeat", "Two beats, the second softer.", [.tap(0.72, 0.28), .tap(at: 0.145, 0.42, 0.22)]),
        make("ratchet", "Ratchet", "Eight even clicks.", (0..<8).map { .tap(at: Double($0 * 75) / 1000, 0.4, 0.88) }),
        make("ripple", "Ripple", "Four taps fading out.", zip(0..., [0.8, 0.5, 0.3, 0.12]).map { index, level in
            .tap(at: Double(index * 110) / 1000, level, 0.4)
        }),
        make(
            "swell", "Swell", "Rises, then falls away.",
            [.sustained(for: 1.2, 0.9, 0.25)],
            [HapticCurve(.intensityMultiplier, points: [.init(0, 0), .init(0.6, 1), .init(1.2, 0)])]
        ),
        make(
            "textureSweep", "Texture sweep", "Same strength, round to crisp.",
            [.sustained(for: 1.5, 0.55, 0)],
            [HapticCurve(.sharpnessOffset, points: [.init(0, 0), .init(1.5, 1)])]
        ),
        make("finish", "Finish", "Three taps that build.", [
            .tap(0.22, 0.35), .tap(at: 0.11, 0.4, 0.6), .tap(at: 0.26, 0.62, 0.85),
        ]),
    ]

    public static subscript(id: String) -> HapticRecipe? { all.first { $0.id == id } }

    private static func make(
        _ id: String, _ name: String, _ note: String, _ events: [HapticEvent], _ curves: [HapticCurve] = []
    ) -> HapticRecipe {
        HapticRecipe(id: id, name: name, pattern: HapticPattern(events, curves: curves), note: note, isFactory: true)
    }
}

public struct HapticLadder: Equatable, Sendable {
    public struct Step: Equatable, Identifiable, Sendable {
        public let id: Int
        public let intensity: Double
        public let sharpness: Double
        public let time: Double

        public var isSilent: Bool { intensity <= 0 }
        public var pattern: HapticPattern { HapticPattern([.tap(intensity, sharpness)]) }
    }

    public static let spacing = 0.45

    public let steps: [Step]

    public static let strength = HapticLadder(
        pairs: [0, 0.05, 0.15, 0.30, 0.50, 0.75, 1].map { ($0, 0.5) }
    )
    public static let texture = HapticLadder(pairs: [0, 0.25, 0.5, 0.75, 1].map { (0.65, $0) })

    private init(pairs: [(Double, Double)]) {
        steps = pairs.enumerated().map { index, pair in
            Step(id: index, intensity: pair.0, sharpness: pair.1, time: Double(index) * Self.spacing)
        }
    }

    public var pattern: HapticPattern {
        HapticPattern(steps.filter { !$0.isSilent }.map { .tap(at: $0.time, $0.intensity, $0.sharpness) })
    }

    public var duration: Double { (steps.last?.time ?? 0) + Self.spacing }

    public func activeStep(at elapsed: Double) -> Int? {
        guard elapsed >= 0, elapsed < duration else { return nil }
        return steps.last { $0.time <= elapsed }?.id
    }
}

public enum SoundRhythm {
    public enum Style: String, Codable, CaseIterable, Sendable {
        case subtle, standard, expressive

        var scale: Double {
            switch self {
            case .subtle: 0.55
            case .standard: 0.8
            case .expressive: 1
            }
        }
    }

    public struct Texture: Equatable, Sendable {
        public let intensity: Double
        public let sharpness: Double

        public init(intensity: Double, sharpness: Double) {
            self.intensity = intensity
            self.sharpness = sharpness
        }

        public init?(_ pattern: HapticPattern) {
            let strongest = pattern.audible.events
                .filter { $0.kind != .tone }
                .map { pattern.requestedLevel(at: $0.time + ($0.end - $0.time) / 2) }
                .max { $0.intensity < $1.intensity }
            guard let strongest, strongest.intensity > 0 else { return nil }
            self.init(intensity: strongest.intensity, sharpness: strongest.sharpness)
        }
    }

    public static func pattern(
        for segments: [SoundSegment], style: Style = .standard, texture: Texture? = nil
    ) -> HapticPattern {
        let consonant = texture ?? Texture(intensity: 0.55 * style.scale, sharpness: 0.9)
        let vowelIntensity = texture?.intensity ?? 0.7 * style.scale
        var time = 0.0
        var events: [HapticEvent] = []
        for segment in segments {
            let length = Double(segment.illustrativeMilliseconds) / 1000
            switch segment.role {
            case .consonant:
                events.append(.sustained(at: time, for: length, consonant.intensity, consonant.sharpness))
            case .vowel:
                events.append(.sustained(at: time, for: length, vowelIntensity, 0.1, attack: 0.1, release: 0.1))
            }
            time += length
        }
        return HapticPattern(events)
    }

    public static func duration(of segments: [SoundSegment]) -> Double {
        Double(segments.reduce(0) { $0 + $1.illustrativeMilliseconds }) / 1000
    }

    public static func activeSegment(at elapsed: Double, in segments: [SoundSegment]) -> Int? {
        var end = 0.0
        for segment in segments {
            end += Double(segment.illustrativeMilliseconds) / 1000
            if elapsed < end { return segment.id }
        }
        return nil
    }
}
