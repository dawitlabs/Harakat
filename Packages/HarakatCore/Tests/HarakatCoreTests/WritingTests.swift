import Foundation
import Testing
@testable import HarakatCore

/// Strokes drawn by formulas of their own, then bent the way a finger bends them.
private struct Hand {
    var random: SeededRandom

    init(seed: UInt64) { random = SeededRandom(state: seed) }

    mutating func write(_ shape: [InkPoint], size: Double, at centre: InkPoint, wobble: Double = 0.035) -> InkStroke {
        let turn = random.between(-12, 12) * .pi / 180
        let stretch = random.between(0.82, 1.22)
        let phase = random.between(0, 6), speed = random.between(2, 5)
        let flat = InkStroke(shape)
        let scale = size / max(flat.width, flat.height)
        let middle = flat.middle
        var points = flat.resampled(40).enumerated().map { index, point in
            let along = Double(index) / 40
            let x = (point.x - middle.x) * scale * stretch, y = (point.y - middle.y) * scale
            return InkPoint(
                centre.x + x * cos(turn) - y * sin(turn) + sin(phase + along * speed) * size * wobble + random.between(-1, 1) * size * 0.01,
                centre.y + x * sin(turn) + y * cos(turn) + cos(phase * 2 + along * speed) * size * wobble + random.between(-1, 1) * size * 0.01
            )
        }
        if random.between(0, 1) < 0.3 { points.reverse() }
        return InkStroke(points)
    }

    mutating func scribble(at centre: InkPoint, size: Double) -> InkStroke {
        var heading = random.between(0, 2 * .pi), turn = 0.0
        var place = centre
        let points = (0..<40).map { _ in
            turn = turn * 0.7 + random.between(-0.45, 0.45)
            heading += turn
            place = InkPoint(place.x + cos(heading) * size / 12, place.y + sin(heading) * size / 12)
            return place
        }
        return InkStroke(points)
    }
}

private struct SeededRandom {
    var state: UInt64

    mutating func between(_ low: Double, _ high: Double) -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return low + Double((z ^ (z >> 31)) >> 11) / Double(1 << 53) * (high - low)
    }
}

private enum Drawn {
    static let line = [InkPoint(1, 0), InkPoint(0, 0.55)]
    static let alif = [InkPoint(0.1, 0), InkPoint(0, 1)]
    static let circle = (0...30).map { InkPoint(cos(Double($0) / 30 * 6.1 - 1.2), sin(Double($0) / 30 * 6.1 - 1.2)) }
    static let waw = spline([(1.1, 1.0), (0.4, 1.05), (0.05, 0.6), (0.5, 0.05), (1.05, 0.35), (1.1, 1.1), (0.8, 1.8), (0.1, 2.1)])
    static let shaddah = spline([(0, 0.1), (0.05, 0.75), (0.35, 0.85), (0.5, 0.2), (0.62, 0.85), (0.92, 0.8), (1.05, 0)])
    static let pointedShaddah = [InkPoint(0, 0), InkPoint(0.25, 0.7), InkPoint(0.5, 0.1), InkPoint(0.75, 0.7), InkPoint(1, 0)]
    static let ya = spline([(1.5, 0.3), (1.1, 0), (0.75, 0.3), (1.0, 0.65), (1.4, 0.95), (1.2, 1.45), (0.6, 1.6), (0.05, 1.35), (0, 0.8)])

    private static func spline(_ knots: [(Double, Double)]) -> [InkPoint] {
        let k = [knots[0]] + knots + [knots[knots.count - 1]]
        return (1..<(k.count - 2)).flatMap { i in
            (0..<8).map { step in
                let t = Double(step) / 8
                func axis(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
                    0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t)
                }
                return InkPoint(axis(k[i - 1].0, k[i].0, k[i + 1].0, k[i + 2].0), axis(k[i - 1].1, k[i].1, k[i + 1].1, k[i + 2].1))
            }
        } + [InkPoint(knots[knots.count - 1].0, knots[knots.count - 1].1)]
    }
}

struct WritingTests {
    private let siin = WritingGround(letters: [.init(index: 0, left: -1150, right: -40, top: -385, bottom: 250)], openEnd: 0)
    private let above = InkPoint(-600, -620)
    private let below = InkPoint(-600, 420)
    private let after = InkPoint(-1420, -60)
    private static let tries = 120

    private func share(_ shape: [InkPoint], size: ClosedRange<Double>, at place: InkPoint, wobble: Double = 0.035, reads expected: Handwriting.Written) -> Double {
        var hand = Hand(seed: 7)
        let hits = (0..<Self.tries).filter { _ in
            let size = hand.random.between(size.lowerBound, size.upperBound)
            return Handwriting.read(hand.write(shape, size: size, at: place, wobble: wobble), on: siin) == expected
        }
        return Double(hits.count) / Double(Self.tries)
    }

    @Test func readsEveryMark() {
        let marks = 130.0...380.0
        #expect(share(Drawn.line, size: marks, at: above, reads: .mark(.fathah, on: 0)) > 0.97)
        #expect(share(Drawn.line, size: marks, at: below, reads: .mark(.kasrah, on: 0)) > 0.97)
        #expect(share(Drawn.waw, size: marks, at: above, reads: .mark(.dammah, on: 0)) > 0.95)
        #expect(share(Drawn.circle, size: marks, at: above, reads: .mark(.sukun, on: 0)) > 0.95)
        #expect(share(Drawn.shaddah, size: marks, at: above, reads: .mark(.shaddah, on: 0)) > 0.95)
        #expect(share(Drawn.pointedShaddah, size: marks, at: above, reads: .mark(.shaddah, on: 0)) > 0.95)
    }

    @Test func readsAShakyFinger() {
        let marks = 130.0...380.0
        #expect(share(Drawn.waw, size: marks, at: above, wobble: 0.09, reads: .mark(.dammah, on: 0)) > 0.85)
        #expect(share(Drawn.circle, size: marks, at: above, wobble: 0.09, reads: .mark(.sukun, on: 0)) > 0.85)
        #expect(share(Drawn.shaddah, size: marks, at: above, wobble: 0.09, reads: .mark(.shaddah, on: 0)) > 0.85)
    }

    @Test func aStrokeOverTheLetterIsTracing() {
        let letter = (0..<30).map { InkPoint(Double($0) * 40, 0) }
        #expect(TraceProgress.overlap(of: InkStroke([InkPoint(0, 30), InkPoint(900, -20)]), with: letter) == 1)
        #expect(TraceProgress.overlap(of: InkStroke([InkPoint(300, -300), InkPoint(500, -260)]), with: letter) == 0)
    }

    @Test func readsLongVowelsAfterTheLastLetter() {
        #expect(share(Drawn.alif, size: 450...750, at: after, reads: .vowel(.alif, after: 0)) > 0.97)
        #expect(share(Drawn.waw, size: 450...750, at: after, reads: .vowel(.waw, after: 0)) > 0.95)
        #expect(share(Drawn.ya, size: 450...750, at: after, reads: .vowel(.ya, after: 0)) > 0.95)
    }

    /// Guessing one of five marks would pass for reading, so nonsense has to come back as nonsense.
    @Test func refusesMostScribbles() {
        var hand = Hand(seed: 21)
        var read: [Handwriting.Written: Int] = [:]
        for _ in 0..<500 { read[Handwriting.read(hand.scribble(at: above, size: 260), on: siin), default: 0] += 1 }
        let curved = read.filter { $0.key != .unclear && $0.key != .mark(.fathah, on: 0) && $0.key != .mark(.kasrah, on: 0) }
        #expect(Double(curved.values.reduce(0, +)) / 500 < 0.15, "\(read)")
    }

    @Test func aMarkGoesOnTheNearestLetter() {
        let word = WritingGround(letters: (0..<3).map { index in
            .init(index: index, left: -300.0 * Double(index + 1), right: -300.0 * Double(index), top: -400, bottom: 100)
        })
        let line = InkStroke([InkPoint(-350, -600), InkPoint(-520, -540)])
        #expect(Handwriting.read(line, on: word) == .mark(.fathah, on: 1))
    }

    @Test func aLineUnderAShaddahIsKasrah() {
        let doubled = WritingGround(letters: [.init(index: 0, left: -1150, right: -40, top: -385, bottom: 250, shaddah: -580)])
        #expect(Handwriting.read(InkStroke([InkPoint(-500, -460), InkPoint(-700, -400)]), on: doubled) == .mark(.kasrah, on: 0))
        #expect(Handwriting.read(InkStroke([InkPoint(-500, -760), InkPoint(-700, -700)]), on: doubled) == .mark(.fathah, on: 0))
    }

    @Test func marksThatOnlySitAboveAreNotReadBelow() {
        var hand = Hand(seed: 3)
        #expect(Handwriting.read(hand.write(Drawn.circle, size: 240, at: below), on: siin) == .belongsAbove(.sukun))
    }

    @Test func aTapIsTooSmallToRead() {
        #expect(Handwriting.read(InkStroke([InkPoint(-600, -600)]), on: siin) == .tooSmall)
        #expect(Handwriting.read(InkStroke([InkPoint(-600, -600), InkPoint(-590, -596)]), on: siin) == .tooSmall)
    }

    @Test func tracingNeedsMostOfTheLetter() {
        var trace = TraceProgress(targets: (0..<100).map { InkPoint(Double($0) * 10, 0) })
        trace.add(InkStroke([InkPoint(0, 10), InkPoint(400, 10)]), reach: 60)
        #expect(!trace.isComplete)
        trace.add(InkStroke([InkPoint(400, 10), InkPoint(800, 10)]), reach: 60)
        #expect(trace.isComplete)
    }

    @Test func longWordsAreSplitAndSpacesDropped() {
        #expect(WritingPages.pages(of: "سَ") == [0..<1])
        #expect(WritingPages.pages(of: "دَرَّسَ") == [0..<3])
        #expect(WritingPages.pages(of: "الْمَدْرَسَةُ") == [0..<4, 4..<7])
        #expect(WritingPages.pages(of: "صَبَاحُ النُّورِ") == [0..<4, 5..<8, 8..<10])
    }

    @Test func everyLetterOfEveryItemIsOnOnePage() throws {
        for item in try Catalog.bundled().items where item.acceptsBuiltAnswer {
            let clusters = Arabic.clusters(in: item.buildStart)
            let covered = WritingPages.pages(of: item.buildStart).flatMap(Array.init)
            #expect(covered == clusters.indices.filter { clusters[$0].base != " " })
        }
    }
}
