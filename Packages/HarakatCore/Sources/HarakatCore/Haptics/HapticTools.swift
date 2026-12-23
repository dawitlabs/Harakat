import Foundation

public struct TouchSample: Codable, Equatable, Sendable {
    public let time: Double
    public let intensity: Double
    public let sharpness: Double

    public init(time: Double, intensity: Double, sharpness: Double) {
        self.time = time
        self.intensity = min(1, max(0, intensity))
        self.sharpness = min(1, max(0, sharpness))
    }
}

public enum GestureCapture {
    static let tolerance = 0.02
    public static let tapThreshold = 0.12

    public static func pattern(from samples: [TouchSample]) -> HapticPattern? {
        guard let first = samples.first, let last = samples.last else { return nil }
        let length = min(last.time - first.time, HapticLimits.holdSeconds)
        guard length >= tapThreshold else { return HapticPattern([.tap(first.intensity, first.sharpness)]) }

        let kept = simplified(samples.filter { $0.time - first.time <= length })
        let base = LiveHapticControl.self
        let intensity = kept.map { sample in
            HapticCurve.Point(
                sample.time - first.time,
                base.init(intensity: sample.intensity, sharpness: sample.sharpness).intensityMultiplier
            )
        }
        let sharpness = kept.map { sample in
            HapticCurve.Point(
                sample.time - first.time,
                base.init(intensity: sample.intensity, sharpness: sample.sharpness).sharpnessOffset
            )
        }
        return HapticPattern(
            [.sustained(for: length, base.baseIntensity, base.baseSharpness)],
            curves: [HapticCurve(.intensityMultiplier, points: intensity), HapticCurve(.sharpnessOffset, points: sharpness)]
        )
    }

    static func simplified(_ samples: [TouchSample]) -> [TouchSample] {
        guard samples.count > 2, let first = samples.first, let last = samples.last else { return samples }
        var worst = (index: 0, error: 0.0)
        for index in 1..<(samples.count - 1) {
            let sample = samples[index]
            let span = max(last.time - first.time, .ulpOfOne)
            let progress = (sample.time - first.time) / span
            let expectedIntensity = first.intensity + (last.intensity - first.intensity) * progress
            let expectedSharpness = first.sharpness + (last.sharpness - first.sharpness) * progress
            let error = max(abs(sample.intensity - expectedIntensity), abs(sample.sharpness - expectedSharpness))
            if error > worst.error { worst = (index, error) }
        }
        guard worst.error > tolerance else { return [first, last] }
        let left = simplified(Array(samples[...worst.index]))
        let right = simplified(Array(samples[worst.index...]))
        return left.dropLast() + right
    }
}

public struct BlindTrial: Equatable, Sendable {
    public enum Version: String, Codable, Sendable { case a = "A", b = "B" }

    public let order: [Version]
    public private(set) var vote: Int?

    public init(using generator: inout some RandomNumberGenerator) {
        order = [Version.a, .b].shuffled(using: &generator)
    }

    public mutating func choose(_ position: Int) {
        guard vote == nil, order.indices.contains(position) else { return }
        vote = position
    }

    public var preferred: Version? { vote.map { order[$0] } }
}

public struct ComposerDocument: Equatable, Sendable {
    public private(set) var pattern: HapticPattern
    public private(set) var beats: [Double]
    private var past: [Snapshot] = []
    private var future: [Snapshot] = []

    private struct Snapshot: Equatable, Sendable {
        let pattern: HapticPattern
        let beats: [Double]
    }

    private static let historyLimit = 100

    public init(pattern: HapticPattern, beats: [Double] = []) {
        self.pattern = pattern
        self.beats = beats
    }

    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }

    public func event(_ id: UUID?) -> HapticEvent? { pattern.events.first { $0.id == id } }

    @discardableResult
    public mutating func add(_ kind: HapticEvent.Kind, at time: Double) -> UUID {
        let event = HapticEvent(
            kind: kind, time: clampedStart(time), duration: kind == .tap ? 0 : 0.2,
            intensity: kind == .tone ? 0.4 : 0.6, sharpness: 0.5
        )
        change { $0.events.append(event) }
        return event.id
    }

    public mutating func update(_ event: HapticEvent) {
        guard let index = pattern.events.firstIndex(where: { $0.id == event.id }) else { return }
        var next = event
        next.time = clampedStart(event.time)
        next.duration = event.kind == .tap ? 0 : min(max(HapticLimits.gridSeconds, event.duration), HapticLimits.previewSeconds)
        next.intensity = min(1, max(0, event.intensity))
        next.sharpness = min(1, max(0, event.sharpness))
        change { $0.events[index] = next }
    }

    public mutating func move(_ id: UUID, to time: Double) {
        guard var event = event(id) else { return }
        event.time = time
        update(event)
    }

    public mutating func trim(_ id: UUID, to duration: Double) {
        guard var event = event(id), event.kind != .tap else { return }
        event.duration = duration
        update(event)
    }

    @discardableResult
    public mutating func duplicate(_ id: UUID) -> UUID? {
        guard var copy = event(id) else { return nil }
        copy.id = UUID()
        copy.time = clampedStart(copy.end + 0.05)
        change { $0.events.append(copy) }
        return copy.id
    }

    public mutating func toggleMute(_ id: UUID) {
        guard var event = event(id) else { return }
        event.isMuted.toggle()
        update(event)
    }

    public mutating func delete(_ id: UUID) {
        guard event(id) != nil else { return }
        change { $0.events.removeAll { $0.id == id } }
    }

    public mutating func quantise(to grid: Double = HapticLimits.gridSeconds) {
        guard grid > 0 else { return }
        change { pattern in
            for index in pattern.events.indices {
                pattern.events[index].time = Self.snap(pattern.events[index].time, to: grid)
                if pattern.events[index].kind != .tap {
                    pattern.events[index].duration = max(grid, Self.snap(pattern.events[index].duration, to: grid))
                }
            }
        }
    }

    public mutating func setCurve(_ parameter: HapticCurve.Parameter, points: [HapticCurve.Point]) {
        let sorted = points
            .map { HapticCurve.Point(max(0, $0.time), min(parameter.range.upperBound, max(parameter.range.lowerBound, $0.value))) }
            .sorted { $0.time < $1.time }
        change { pattern in
            pattern.curves.removeAll { $0.parameter == parameter }
            if !sorted.isEmpty { pattern.curves.append(HapticCurve(parameter, points: sorted)) }
        }
    }

    public mutating func toggleBeat(at time: Double) {
        remember()
        let snapped = Self.snap(clampedStart(time), to: 0.05)
        if let index = beats.firstIndex(where: { abs($0 - snapped) < 0.001 }) {
            beats.remove(at: index)
        } else {
            beats = (beats + [snapped]).sorted()
        }
    }

    public mutating func undo() {
        guard let previous = past.popLast() else { return }
        future.append(Snapshot(pattern: pattern, beats: beats))
        pattern = previous.pattern
        beats = previous.beats
    }

    public mutating func redo() {
        guard let next = future.popLast() else { return }
        past.append(Snapshot(pattern: pattern, beats: beats))
        pattern = next.pattern
        beats = next.beats
    }

    private mutating func change(_ body: (inout HapticPattern) -> Void) {
        var next = pattern
        body(&next)
        guard next != pattern else { return }
        remember()
        pattern = next
    }

    private mutating func remember() {
        past.append(Snapshot(pattern: pattern, beats: beats))
        if past.count > Self.historyLimit { past.removeFirst() }
        future = []
    }

    private func clampedStart(_ time: Double) -> Double {
        min(max(0, time), HapticLimits.previewSeconds)
    }

    private static func snap(_ value: Double, to grid: Double) -> Double {
        let steps = (value / grid).rounded()
        return (steps * grid * 1000).rounded() / 1000
    }
}
