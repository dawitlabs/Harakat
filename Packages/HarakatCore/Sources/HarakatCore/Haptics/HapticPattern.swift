import Foundation

public struct HapticEvent: Codable, Equatable, Identifiable, Sendable {
    public enum Kind: String, Codable, CaseIterable, Sendable { case tap, sustained, tone }

    public var id: UUID
    public var kind: Kind
    public var time: Double
    public var duration: Double
    public var intensity: Double
    public var sharpness: Double
    public var attack: Double
    public var decay: Double
    public var release: Double
    public var sustains: Bool
    public var isMuted: Bool

    public init(
        id: UUID = UUID(), kind: Kind, time: Double = 0, duration: Double = 0,
        intensity: Double, sharpness: Double,
        attack: Double = 0, decay: Double = 0, release: Double = 0, sustains: Bool = true, isMuted: Bool = false
    ) {
        self.id = id
        self.kind = kind
        self.time = time
        self.duration = kind == .tap ? 0 : duration
        self.intensity = intensity
        self.sharpness = sharpness
        self.attack = attack
        self.decay = decay
        self.release = release
        self.sustains = sustains
        self.isMuted = isMuted
    }

    public static func tap(at time: Double = 0, _ intensity: Double, _ sharpness: Double) -> HapticEvent {
        HapticEvent(kind: .tap, time: time, intensity: intensity, sharpness: sharpness)
    }

    public static func sustained(
        at time: Double = 0, for duration: Double, _ intensity: Double, _ sharpness: Double,
        attack: Double = 0, release: Double = 0
    ) -> HapticEvent {
        HapticEvent(
            kind: .sustained, time: time, duration: duration,
            intensity: intensity, sharpness: sharpness, attack: attack, release: release
        )
    }

    public var end: Double { time + (kind == .tap ? HapticLimits.tapFootprint : duration) }
}

public struct HapticCurve: Codable, Equatable, Identifiable, Sendable {
    public enum Parameter: String, Codable, Sendable {
        case intensityMultiplier, sharpnessOffset

        public var range: ClosedRange<Double> {
            switch self {
            case .intensityMultiplier: 0...1
            case .sharpnessOffset: -1...1
            }
        }

        public var neutral: Double {
            switch self {
            case .intensityMultiplier: 1
            case .sharpnessOffset: 0
            }
        }
    }

    public struct Point: Codable, Equatable, Sendable {
        public var time: Double
        public var value: Double

        public init(_ time: Double, _ value: Double) {
            self.time = time
            self.value = value
        }
    }

    public var id: UUID
    public var parameter: Parameter
    public var time: Double
    public var points: [Point]

    public init(id: UUID = UUID(), _ parameter: Parameter, at time: Double = 0, points: [Point]) {
        self.id = id
        self.parameter = parameter
        self.time = time
        self.points = points
    }

    public func value(at patternTime: Double) -> Double? {
        let local = patternTime - time
        guard let first = points.first, let last = points.last, local >= first.time else { return nil }
        guard local < last.time else { return last.value }
        for (left, right) in zip(points, points.dropFirst()) where local <= right.time {
            let span = right.time - left.time
            guard span > 0 else { return right.value }
            return left.value + (right.value - left.value) * (local - left.time) / span
        }
        return last.value
    }

    /// Core Haptics accepts a limited number of control points per curve, so long gestures are split.
    public func split(maximumPoints: Int = HapticLimits.pointsPerCurve) -> [HapticCurve] {
        guard points.count > maximumPoints, maximumPoints > 1 else { return [self] }
        var pieces: [HapticCurve] = []
        var start = 0
        while start < points.count - 1 {
            let end = min(start + maximumPoints - 1, points.count - 1)
            let origin = points[start].time
            let slice = points[start...end].map { Point($0.time - origin, $0.value) }
            pieces.append(HapticCurve(parameter, at: time + origin, points: slice))
            start = end
        }
        return pieces
    }
}

public struct HapticPattern: Codable, Equatable, Sendable {
    public var events: [HapticEvent]
    public var curves: [HapticCurve]

    public init(_ events: [HapticEvent], curves: [HapticCurve] = []) {
        self.events = events
        self.curves = curves
    }

    public var duration: Double { events.map(\.end).max() ?? 0 }
    public var audible: HapticPattern {
        HapticPattern(events.filter { !$0.isMuted }, curves: curves)
    }
    public var isSilent: Bool {
        audible.events.allSatisfy { $0.intensity <= 0 }
    }

    public func requestedLevel(at time: Double) -> (intensity: Double, sharpness: Double) {
        var intensity = 0.0
        var sharpness = 0.0
        for event in audible.events where event.kind != .tone && time >= event.time && time <= event.end {
            let level = event.intensity * multiplier(at: time)
            if level >= intensity {
                intensity = level
                sharpness = min(1, max(0, event.sharpness + offset(at: time)))
            }
        }
        return (intensity, sharpness)
    }

    private func multiplier(at time: Double) -> Double {
        curves.filter { $0.parameter == .intensityMultiplier }.compactMap { $0.value(at: time) }.last ?? 1
    }

    private func offset(at time: Double) -> Double {
        curves.filter { $0.parameter == .sharpnessOffset }.compactMap { $0.value(at: time) }.last ?? 0
    }

    public func repeated(_ count: Int, gap: Double) -> HapticPattern {
        let times = min(max(1, count), HapticLimits.maximumRepeats)
        let stride = duration + max(0, gap)
        var result = HapticPattern([])
        for index in 0..<times {
            let shift = Double(index) * stride
            result.events += events.map { event in
                var copy = event
                copy.id = UUID()
                copy.time += shift
                return copy
            }
            result.curves += curves.map { HapticCurve($0.parameter, at: $0.time + shift, points: $0.points) }
        }
        return result
    }

    public func selecting(_ range: ClosedRange<Double>) -> HapticPattern {
        let kept = events.filter { $0.time >= range.lowerBound && $0.time <= range.upperBound }.map { event in
            var copy = event
            copy.time -= range.lowerBound
            copy.duration = min(copy.duration, range.upperBound - event.time)
            return copy
        }
        let shifted = curves.map { curve in
            let start = curve.time - range.lowerBound
            guard start < 0 else { return HapticCurve(curve.parameter, at: start, points: curve.points) }
            let opening = curve.value(at: range.lowerBound) ?? curve.parameter.neutral
            let rest = curve.points
                .map { HapticCurve.Point($0.time + start, $0.value) }
                .filter { $0.time > 0 }
            return HapticCurve(curve.parameter, points: [HapticCurve.Point(0, opening)] + rest)
        }
        return HapticPattern(kept, curves: shifted)
    }

    public var problems: [String] {
        var problems: [String] = []
        if events.isEmpty { problems.append("Add at least one event.") }
        if events.count > HapticLimits.maximumEvents {
            problems.append("Use \(HapticLimits.maximumEvents) events or fewer.")
        }
        for (index, event) in events.enumerated() {
            let label = "Event \(index + 1)"
            let numbers = [event.time, event.duration, event.intensity, event.sharpness, event.attack, event.decay, event.release]
            guard numbers.allSatisfy(\.isFinite) else {
                problems.append("\(label) has a value that is not a number.")
                continue
            }
            if event.time < 0 || event.end > HapticLimits.maximumDuration {
                problems.append("\(label) must sit between 0 and \(Int(HapticLimits.maximumDuration)) seconds.")
            }
            if event.kind != .tap, event.duration <= 0 {
                problems.append("\(label) needs a length above zero.")
            }
            let levels = [event.intensity, event.sharpness, event.attack, event.decay, event.release]
            if levels.contains(where: { !(0...1).contains($0) }) {
                problems.append("\(label) has a level outside 0 to 1.")
            }
        }
        for (index, curve) in curves.enumerated() {
            let label = "Curve \(index + 1)"
            let values = [curve.time] + curve.points.flatMap { [$0.time, $0.value] }
            guard values.allSatisfy(\.isFinite) else {
                problems.append("\(label) has a value that is not a number.")
                continue
            }
            if curve.points.isEmpty { problems.append("\(label) has no points.") }
            if curve.points.contains(where: { !curve.parameter.range.contains($0.value) }) {
                problems.append("\(label) has a level out of range.")
            }
            if curve.time < 0 || curve.points.contains(where: { $0.time < 0 }) {
                problems.append("\(label) starts before the pattern.")
            }
            if zip(curve.points, curve.points.dropFirst()).contains(where: { $0.time > $1.time }) {
                problems.append("\(label) has points out of order.")
            }
        }
        return problems
    }
}

public enum HapticLimits {
    public static let holdSeconds = 3.0
    public static let previewSeconds = 10.0
    public static let maximumDuration = 30.0
    public static let maximumEvents = 512
    public static let maximumFileBytes = 256 * 1024
    public static let maximumRepeats = 5
    public static let pointsPerCurve = 16
    public static let tapFootprint = 0.03
    public static let gridSeconds = 0.01
}

public struct LiveHapticControl: Equatable, Sendable {
    public static let baseIntensity = 1.0
    public static let baseSharpness = 0.5

    public let intensityMultiplier: Double
    public let sharpnessOffset: Double

    public init(intensity: Double, sharpness: Double) {
        intensityMultiplier = min(1, max(0, intensity)) / Self.baseIntensity
        sharpnessOffset = min(1, max(0, sharpness)) - Self.baseSharpness
    }
}
