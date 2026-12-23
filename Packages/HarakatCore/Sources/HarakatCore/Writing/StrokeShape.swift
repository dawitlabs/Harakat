import Foundation

/// The shapes a finger makes when writing a mark or a long vowel, before their place gives them a meaning.
enum StrokeShape: CaseIterable {
    case line, circle, curl, doubleHump, bowl

    static func read(_ stroke: InkStroke) -> StrokeShape? {
        if isStraight(stroke) { return .line }
        let cloud = PointCloud(stroke)
        var best: [StrokeShape: Double] = [:]
        for (shape, sample) in samples {
            best[shape] = min(best[shape] ?? .infinity, cloud.difference(from: sample))
        }
        let ranked = best.sorted { $0.value < $1.value }
        guard ranked.count > 1, ranked[0].value < ranked[0].key.farthest, ranked[0].value < ranked[1].value * clearLead else { return nil }
        return ranked[0].key
    }

    private static let straightness = 0.86
    private static let clearLead = 0.95

    /// Two humps come out more unevenly than a ring or a curl, so they are given more room.
    private var farthest: Double { self == .doubleHump ? 0.135 : 0.11 }

    private static func isStraight(_ stroke: InkStroke) -> Bool {
        guard let first = stroke.points.first, let last = stroke.points.last else { return false }
        return first.distance(to: last) >= stroke.length * straightness
    }

    private static let samples: [(StrokeShape, PointCloud)] = {
        var made: [(StrokeShape, PointCloud)] = []
        func add(_ shape: StrokeShape, _ points: [InkPoint]) { made.append((shape, PointCloud(InkStroke(points)))) }

        for (width, sweep) in [(1.0, 1.0), (0.75, 1.0), (1.3, 1.0), (1.0, 0.86), (1.0, 1.15)] {
            add(.circle, arc(centre: InkPoint(0, 0), width: width, height: 1, from: -90, sweep: 360 * sweep))
        }
        for (loop, reach, drop) in [(1.0, 1.0, 1.0), (1.0, 1.4, 0.8), (0.8, 0.7, 1.4), (1.0, 1.7, 1.3), (1.2, 0.5, 0.9)] {
            let ring = arc(centre: InkPoint(0, 0), width: loop, height: loop, from: 20, sweep: -360)
            let tail = curve(ring[ring.count - 1], InkPoint(0.5 * loop, 0.5 + drop * 0.6), InkPoint(0.5 * loop - reach, 0.5 * loop + drop))
            add(.curl, ring + tail)
        }
        for drop in [0.8, 1.2] {
            let hook = arc(centre: InkPoint(0, 0), width: 1, height: 1, from: 70, sweep: 290)
            add(.curl, hook + curve(hook[hook.count - 1], InkPoint(0.5, 0.5 + drop * 0.6), InkPoint(-0.5, 0.5 + drop)))
        }
        for (height, middle) in [(0.6, 0.0), (0.9, 0.0), (0.6, 0.25), (0.45, 0.0)] {
            add(.doubleHump, humps(height: height, middle: middle, isRound: true))
            add(.doubleHump, humps(height: height, middle: middle, isRound: false))
        }
        add(.bowl, smooth([(0.85, 0.15), (0.6, 0), (0.42, 0.2), (0.6, 0.42), (0.85, 0.58), (0.75, 0.88), (0.4, 1), (0.05, 0.85), (0, 0.55)]))
        add(.bowl, smooth([(1.05, 0.25), (0.75, 0.22), (0.55, 0.4), (0.8, 0.58), (0.72, 0.88), (0.35, 1), (0.03, 0.85), (0, 0.5)]))
        add(.bowl, smooth([(1, 0.1), (0.7, 0), (0.55, 0.2), (0.9, 0.42), (0.8, 0.68), (0.4, 0.72), (0, 0.6), (-0.1, 0.3)]))
        return made
    }()

    static func arc(centre: InkPoint, width: Double, height: Double, from start: Double, sweep: Double) -> [InkPoint] {
        (0...24).map { step in
            let angle = (start + sweep * Double(step) / 24) * .pi / 180
            return InkPoint(centre.x + cos(angle) * width / 2, centre.y + sin(angle) * height / 2)
        }
    }

    static func curve(_ from: InkPoint, _ pull: InkPoint, _ to: InkPoint) -> [InkPoint] {
        (1...12).map { step in
            let t = Double(step) / 12, s = 1 - t
            return InkPoint(
                s * s * from.x + 2 * s * t * pull.x + t * t * to.x,
                s * s * from.y + 2 * s * t * pull.y + t * t * to.y
            )
        }
    }

    private static func humps(height: Double, middle: Double, isRound: Bool) -> [InkPoint] {
        (0...32).map { step in
            let x = Double(step) / 32
            let phase = (x * 2).truncatingRemainder(dividingBy: 1)
            let depth = isRound ? sin(phase * .pi).squareRoot() : 1 - abs(phase * 2 - 1)
            let floor = middle * (1 - abs(x * 2 - 1))
            return InkPoint(x, height * max(step == 32 ? 0 : depth, floor))
        }
    }

    private static func smooth(_ corners: [(Double, Double)]) -> [InkPoint] {
        let points = corners.map { InkPoint($0.0, $0.1) }
        var result = [points[0]]
        for index in 1..<(points.count - 1) {
            let next = index == points.count - 2 ? points[index + 1] : midpoint(points[index], points[index + 1])
            result += curve(result[result.count - 1], points[index], next)
        }
        return result
    }

    private static func midpoint(_ a: InkPoint, _ b: InkPoint) -> InkPoint { InkPoint((a.x + b.x) / 2, (a.y + b.y) / 2) }
}

/// A stroke as a set of points with its size and place removed. Which end it was drawn from makes no difference.
struct PointCloud {
    private static let count = 32
    private let points: [InkPoint]

    init(_ stroke: InkStroke) {
        let even = stroke.resampled(Self.count)
        let size = max(stroke.width, stroke.height, .ulpOfOne)
        let x = even.reduce(0) { $0 + $1.x } / Double(even.count)
        let y = even.reduce(0) { $0 + $1.y } / Double(even.count)
        points = even.map { InkPoint(($0.x - x) / size, ($0.y - y) / size) }
    }

    /// Matching in order tells close shapes apart. Matching to the nearest point lets a circle start anywhere.
    func difference(from other: PointCloud) -> Double {
        let forwards = gap(to: other.points)
        return min(forwards, gap(to: other.points.reversed()), nearest(to: other))
    }

    private func gap(to others: [InkPoint]) -> Double {
        zip(points, others).reduce(0) { $0 + $1.0.distance(to: $1.1) } / Double(points.count)
    }

    private func nearest(to other: PointCloud) -> Double {
        max(Self.reach(from: points, to: other.points), Self.reach(from: other.points, to: points)) * 1.6
    }

    private static func reach(from points: [InkPoint], to others: [InkPoint]) -> Double {
        var total = 0.0
        for point in points {
            var closest = Double.infinity
            for other in others {
                let dx = point.x - other.x, dy = point.y - other.y
                closest = min(closest, dx * dx + dy * dy)
            }
            total += closest.squareRoot()
        }
        return total / Double(points.count)
    }
}
