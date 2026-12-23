/// A finger position in letter units: 1000 to the em, y growing downwards.
public struct InkPoint: Codable, Equatable, Hashable, Sendable {
    public var x: Double
    public var y: Double

    public init(_ x: Double, _ y: Double) {
        self.x = x
        self.y = y
    }

    func distance(to other: InkPoint) -> Double {
        let dx = x - other.x, dy = y - other.y
        return (dx * dx + dy * dy).squareRoot()
    }
}

public struct InkStroke: Equatable, Sendable {
    public var points: [InkPoint]

    public init(_ points: [InkPoint]) { self.points = points }

    public var length: Double {
        zip(points, points.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) }
    }

    var minX: Double { points.map(\.x).min() ?? 0 }
    var maxX: Double { points.map(\.x).max() ?? 0 }
    var minY: Double { points.map(\.y).min() ?? 0 }
    var maxY: Double { points.map(\.y).max() ?? 0 }
    var width: Double { maxX - minX }
    var height: Double { maxY - minY }
    var middle: InkPoint { InkPoint((minX + maxX) / 2, (minY + maxY) / 2) }

    /// The same path as evenly spaced points, so a slow finger counts no more than a fast one.
    public func resampled(_ count: Int) -> [InkPoint] {
        guard let first = points.first, count > 1 else { return points }
        let step = length / Double(count - 1)
        guard step > 0 else { return Array(repeating: first, count: count) }
        var result = [first]
        var walked = 0.0
        for (from, to) in zip(points, points.dropFirst()) {
            let span = from.distance(to: to)
            guard span > 0 else { continue }
            while result.count < count, Double(result.count) * step <= walked + span {
                let part = (Double(result.count) * step - walked) / span
                result.append(InkPoint(from.x + (to.x - from.x) * part, from.y + (to.y - from.y) * part))
            }
            walked += span
        }
        while result.count < count, let last = points.last { result.append(last) }
        return result
    }
}

/// How much of a printed letter the finger has gone over.
public struct TraceProgress: Equatable, Sendable {
    public private(set) var isComplete = false
    private var waiting: [InkPoint]
    private let total: Int

    public static let enough = 0.72
    /// Half a printed stem, plus room for a finger to wander.
    public static let reach = 95.0

    public init(targets: [InkPoint]) {
        waiting = targets
        total = targets.count
    }

    public var share: Double { total == 0 ? 1 : 1 - Double(waiting.count) / Double(total) }

    public mutating func add(_ stroke: InkStroke, reach: Double = TraceProgress.reach) {
        let steps = max(2, Int(stroke.length / (reach / 2)) + 1)
        let path = stroke.resampled(steps)
        waiting.removeAll { target in path.contains { $0.distance(to: target) <= reach } }
        isComplete = isComplete || share >= Self.enough
    }

    /// The part of a stroke that runs over printed letters, from 0 to 1.
    public static func overlap(of stroke: InkStroke, with letters: [InkPoint], slack: Double = 65) -> Double {
        let path = stroke.resampled(24)
        guard !path.isEmpty else { return 0 }
        let on = path.filter { point in letters.contains { $0.distance(to: point) <= slack } }
        return Double(on.count) / Double(path.count)
    }
}
