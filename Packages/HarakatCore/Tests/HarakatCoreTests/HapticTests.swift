import Foundation
import Testing
@testable import HarakatCore

@MainActor
final class FakeEngine: HapticEngine {
    struct Broken: Error, LocalizedError { var errorDescription: String? { "The engine refused." } }

    var supportsHaptics = true
    var onReset: (() -> Void)?
    var onStop: ((String) -> Void)?
    var log: [String] = []
    var played: [HapticPattern] = []
    var controls: [LiveHapticControl] = []
    var failsToStart = false
    var holdsStart = false
    private var waiting: [CheckedContinuation<Void, Never>] = []

    func start() async throws {
        log.append("start")
        if failsToStart { throw Broken() }
        if holdsStart { await withCheckedContinuation { waiting.append($0) } }
    }

    func releaseStart() {
        holdsStart = false
        waiting.forEach { $0.resume() }
        waiting = []
    }

    var isWaiting: Bool { !waiting.isEmpty }

    func play(_ pattern: HapticPattern) throws { log.append("play"); played.append(pattern) }
    func beginSustained(from control: LiveHapticControl, limit: Double) throws {
        log.append("hold \(limit)")
        controls.append(control)
    }
    func update(_ control: LiveHapticControl) throws { controls.append(control) }
    func stopPlayers() { log.append("stop") }
    func shutDown() { log.append("shutDown") }
}

actor Sleepers {
    private var sleeping: [(id: Int, deadline: Double, resume: CheckedContinuation<Void, Never>)] = []
    private var nextID = 0

    var count: Int { sleeping.count }

    func wait(until deadline: Double) async {
        nextID += 1
        let id = nextID
        await withCheckedContinuation { sleeping.append((id, deadline, $0)) }
    }

    func wake(at time: Double) {
        let due = sleeping.filter { $0.deadline <= time }
        sleeping.removeAll { $0.deadline <= time }
        due.forEach { $0.resume.resume() }
    }
}

struct ManualClock: HapticClock {
    let sleepers = Sleepers()
    func now() -> Double { 100 }
    func sleep(for seconds: Double) async throws { await sleepers.wait(until: seconds) }
}

@MainActor
@Suite struct HapticControllerTests {
    let engine = FakeEngine()
    let clock = ManualClock()
    let controller: HapticController
    let tap = HapticPattern([.tap(0.5, 0.5)])

    init() { controller = HapticController(engine: engine, clock: clock) }

    func eventually(_ condition: () async -> Bool) async {
        for _ in 0..<10_000 {
            if await condition() { return }
            await Task.yield()
        }
        Issue.record("the condition never became true")
    }

    @Test func creatingTheControllerPlaysNothing() {
        #expect(engine.log.isEmpty && controller.state == .idle)
    }

    @Test func zeroIsSilentAndFullReachesTheEngine() async {
        #expect(await controller.play(HapticPattern([.tap(0, 0.5)]), label: "Zero") == .silent)
        #expect(engine.log.isEmpty)
        #expect(await controller.play(HapticPattern([.tap(1, 1)]), label: "Full") == .played)
        #expect(engine.played.last?.events.first?.intensity == 1)
    }

    @Test func oneInteractionPlaysOnce() async {
        let id = UUID()
        #expect(await controller.play(tap, label: "Correct", interaction: id) == .played)
        #expect(await controller.play(tap, label: "Correct", interaction: id) == .duplicate)
        #expect(engine.played.count == 1)
    }

    @Test func stoppingDuringAColdStartPreventsPlayback() async {
        engine.holdsStart = true
        let pending = Task { await controller.play(tap, label: "Late") }
        await eventually { engine.isWaiting }
        controller.stop()
        engine.releaseStart()
        #expect(await pending.value == .superseded)
        #expect(engine.played.isEmpty && controller.playback == nil)
    }

    @Test func aNewerRequestWinsOverAStaleOne() async {
        engine.holdsStart = true
        let first = Task { await controller.play(tap, label: "First") }
        await eventually { engine.isWaiting }
        let second = Task { await controller.play(HapticPattern([.tap(0.9, 0.1)]), label: "Second") }
        await eventually { engine.log.filter { $0 == "start" }.count == 2 }
        engine.releaseStart()
        #expect(await first.value == .superseded)
        #expect(await second.value == .played)
        #expect(engine.played.count == 1 && controller.playback?.label == "Second")
    }

    @Test func holdsEndAtTheLimit() async {
        #expect(await controller.beginHold(intensity: 0.8, sharpness: 0.75) == .played)
        #expect(engine.log.contains("hold 3.0"))
        #expect(engine.controls == [LiveHapticControl(intensity: 0.8, sharpness: 0.75)])
        await eventually { await clock.sleepers.count == 1 }
        await clock.sleepers.wake(at: HapticLimits.holdSeconds)
        await eventually { controller.playback == nil }
        #expect(engine.log.last == "stop")
    }

    @Test func movingWithoutChangeSendsNothing() async {
        await controller.beginHold(intensity: 0.5, sharpness: 0.5)
        controller.updateHold(intensity: 0.5, sharpness: 0.5)
        controller.updateHold(intensity: 0.6, sharpness: 0.5)
        controller.stop()
        controller.updateHold(intensity: 0.7, sharpness: 0.5)
        #expect(engine.controls.map(\.intensityMultiplier) == [0.5, 0.6])
    }

    @Test func aResetNeverResumesTheOldPattern() async {
        await controller.beginHold(intensity: 1, sharpness: 0.5)
        engine.onReset?()
        #expect(controller.playback == nil && controller.state == .idle)
        controller.updateHold(intensity: 0.2, sharpness: 0.2)
        #expect(engine.controls.count == 1)
        #expect(await controller.play(tap, label: "Fresh") == .played)
        #expect(engine.log.filter { $0 == "start" }.count == 2)
        #expect(controller.diagnostics.resets == 1)
    }

    @Test func switchedOffSuspendedAndUnsupportedStaySilent() async {
        controller.isEnabled = false
        #expect(await controller.play(tap, label: "Off") == .disabled)
        controller.isEnabled = true
        controller.isSuspended = true
        #expect(await controller.beginHold(intensity: 1, sharpness: 1) == .disabled)
        let old = FakeEngine()
        old.supportsHaptics = false
        let unsupported = HapticController(engine: old, clock: clock)
        #expect(await unsupported.play(tap, label: "None") == .unsupported)
        #expect(engine.log.isEmpty && old.log.isEmpty)
    }

    @Test func turningHapticsOffStopsWhatIsPlaying() async {
        await controller.play(FactoryRecipes["swell"]!.pattern, label: "Swell")
        controller.isEnabled = false
        #expect(controller.playback == nil && engine.log.last == "stop")
    }

    @Test func aFailedStartIsReportedAndCanBeRetried() async {
        engine.failsToStart = true
        #expect(await controller.play(tap, label: "Broken") == .failed("The engine refused."))
        #expect(controller.state == .failed("The engine refused."))
        engine.failsToStart = false
        #expect(await controller.play(tap, label: "Again") == .played)
    }

    @Test func longPatternsAreCutToThePreviewWindow() async {
        let long = HapticPattern([.tap(1, 1), .sustained(at: 5, for: 20, 0.5, 0.5)])
        #expect(await controller.play(long, label: "Long") == .played)
        #expect((engine.played.last?.duration ?? 99) <= HapticLimits.previewSeconds)
    }
}

@Suite struct HapticPatternTests {
    @Test func factoryValuesMatchTheBrief() throws {
        func taps(_ id: String) throws -> [[Double]] {
            try #require(FactoryRecipes[id]).pattern.events.map { [($0.time * 1000).rounded(), $0.intensity, $0.sharpness] }
        }
        #expect(try taps("feather") == [[0, 0.08, 0.15]])
        #expect(try taps("fullImpact") == [[0, 1, 0.85]])
        #expect(try taps("heartbeat") == [[0, 0.72, 0.28], [145, 0.42, 0.22]])
        #expect(try taps("ratchet").map(\.[0]) == [0, 75, 150, 225, 300, 375, 450, 525])
        #expect(try taps("ripple").map(\.[1]) == [0.8, 0.5, 0.3, 0.12])
        #expect(try taps("finish").map(\.[0]) == [0, 110, 260])
        #expect(FactoryRecipes.all.count == 12)
        #expect(FactoryRecipes.all.allSatisfy { $0.pattern.problems.isEmpty && $0.isFactory })
        let swell = try #require(FactoryRecipes["swell"]).pattern
        #expect(abs(swell.requestedLevel(at: 0.6).intensity - 0.9) < 0.001)
        #expect(swell.requestedLevel(at: 0).intensity == 0)
        let sweep = try #require(FactoryRecipes["textureSweep"]).pattern
        #expect(sweep.requestedLevel(at: 1.5).sharpness == 1)
    }

    @Test func laddersFollowTheBrief() {
        #expect(HapticLadder.strength.steps.map(\.intensity) == [0, 0.05, 0.15, 0.30, 0.50, 0.75, 1])
        #expect(HapticLadder.strength.pattern.events.count == 6)
        #expect(HapticLadder.texture.steps.map(\.sharpness) == [0, 0.25, 0.5, 0.75, 1])
        #expect(HapticLadder.strength.activeStep(at: 0.46) == 1)
        #expect(HapticLadder.strength.activeStep(at: 99) == nil)
    }

    @Test func liveControlsConvertToMultipliersAndOffsets() {
        #expect(LiveHapticControl(intensity: 0.25, sharpness: 0) == LiveHapticControl(intensity: 0.25, sharpness: -4))
        #expect(LiveHapticControl(intensity: 0.25, sharpness: 1).sharpnessOffset == 0.5)
        #expect(LiveHapticControl(intensity: 9, sharpness: 0.5).intensityMultiplier == 1)
    }

    @Test func longCurvesSplitWithoutLosingShape() {
        let points = (0..<50).map { HapticCurve.Point(Double($0) / 10, Double($0 % 7) / 7) }
        let curve = HapticCurve(.intensityMultiplier, at: 0.5, points: points)
        let pieces = curve.split()
        #expect(pieces.allSatisfy { $0.points.count <= HapticLimits.pointsPerCurve })
        for point in points {
            let time = point.time + 0.5
            let value = pieces.last { $0.time <= time + 1e-9 }?.value(at: time)
            #expect(abs((value ?? -1) - point.value) < 1e-6)
        }
    }

    @Test func everyFactoryRecipeSurvivesAFileRoundTrip() throws {
        for recipe in FactoryRecipes.all {
            let original = recipe.pattern
            let restored = try HapticFile.read(HapticFile.export(original, name: recipe.name))
            #expect(restored.events.count == original.events.count)
            for step in 0...20 {
                let time = original.duration * Double(step) / 20
                let (before, after) = (original.requestedLevel(at: time), restored.requestedLevel(at: time))
                #expect(abs(before.intensity - after.intensity) < 1e-6, "\(recipe.id)")
                #expect(abs(before.sharpness - after.sharpness) < 1e-6, "\(recipe.id)")
            }
        }
    }

    @Test func mutedEventsStayOutOfTheFile() throws {
        var muted = HapticEvent.tap(1, 1)
        muted.isMuted = true
        let data = try HapticFile.export(HapticPattern([.tap(0.3, 0.3), muted]), name: "Mixed")
        #expect(try HapticFile.read(data).events.count == 1)
    }

    static func file(_ entry: String, version: String = "1.0") -> Data {
        Data(#"{"Version": \#(version), "Pattern": [\#(entry)]}"#.utf8)
    }

    @Test(arguments: [
        (Data("hello".utf8), HapticFileProblem.notHapticFile),
        (Data(#"{"Version": 1}"#.utf8), .notHapticFile),
        (file("", version: "2.0"), .unsupportedVersion("2")),
        (file(#"{"Event": {"Time": 0, "EventType": "AudioCustom", "EventWaveformPath": "../../x.wav"}}"#),
         .unsupported(entry: 1, what: "a separate sound file")),
        (file(#"{"Event": {"Time": 0, "EventType": "Mystery"}}"#), .unsupported(entry: 1, what: "“Mystery”")),
        (file(#"{"Parameter": {"Time": 0}}"#), .unsupported(entry: 1, what: "“Parameter”")),
        (file(#"{"Event": {"EventType": "HapticTransient"}}"#), .invalidNumber(entry: 1, field: "time")),
        (file(#"{"Event": {"Time": 0, "EventType": "HapticContinuous"}}"#), .invalidNumber(entry: 1, field: "duration")),
        (file(#"{"Event": {"Time": -1, "EventType": "HapticTransient"}}"#),
         .invalidPattern(["Event 1 must sit between 0 and 30 seconds."])),
        (file(""), .invalidPattern(["Add at least one event."])),
    ])
    func damagedFilesAreRefusedWithAReason(data: Data, expected: HapticFileProblem) {
        #expect(throws: expected) { try HapticFile.read(data) }
        #expect(!expected.guidance.isEmpty)
    }

    @Test func oversizedFilesAreRefusedBeforeParsing() {
        let data = Data(count: HapticLimits.maximumFileBytes + 1)
        #expect(throws: HapticFileProblem.tooLarge(data.count)) { try HapticFile.read(data) }
    }

    @Test func aGestureBecomesAnEditableCurve() throws {
        let samples = (0...100).map { step in
            let time = Double(step) / 50
            return TouchSample(time: time, intensity: time / 2, sharpness: 1 - time / 2)
        }
        let pattern = try #require(GestureCapture.pattern(from: samples))
        #expect(pattern.problems.isEmpty)
        #expect(pattern.curves.allSatisfy { $0.points.count == 2 })
        #expect(abs(pattern.requestedLevel(at: 1).intensity - 0.5) < 0.02)
        #expect(abs(pattern.requestedLevel(at: 1).sharpness - 0.5) < 0.02)
        let tap = GestureCapture.pattern(from: [TouchSample(time: 0, intensity: 0.4, sharpness: 0.9)])
        #expect(tap?.events.first?.kind == .tap)
        #expect(GestureCapture.pattern(from: []) == nil)
    }

    @Test func blindTrialsRevealOnlyAfterOneVote() {
        var generator = SystemRandomNumberGenerator()
        var firsts: Set<BlindTrial.Version> = []
        for _ in 0..<100 {
            var trial = BlindTrial(using: &generator)
            firsts.insert(trial.order[0])
            #expect(Set(trial.order) == [.a, .b] && trial.preferred == nil)
            trial.choose(1)
            trial.choose(0)
            #expect(trial.preferred == trial.order[1])
        }
        #expect(firsts.count == 2)
    }

    @Test func theComposerEditsUndoesAndSnaps() throws {
        var document = ComposerDocument(pattern: HapticPattern([.tap(0.5, 0.5)]))
        let start = document
        let id = document.add(.sustained, at: 0.123)
        document.trim(id, to: 0.257)
        document.quantise()
        #expect(document.event(id)?.time == 0.12 && document.event(id)?.duration == 0.26)
        document.move(id, to: -3)
        #expect(document.event(id)?.time == 0)
        let duplicated = document.duplicate(id)
        let copy = try #require(duplicated)
        document.toggleMute(copy)
        #expect(document.pattern.audible.events.count == 2)
        document.delete(copy)
        while document.canUndo { document.undo() }
        #expect(document.pattern == start.pattern)
        while document.canRedo { document.redo() }
        #expect(document.pattern.events.count == 2)
    }

    @Test func rangesAndRepeatsStayBounded() {
        let sweep = FactoryRecipes["textureSweep"]!.pattern
        #expect(sweep.repeated(99, gap: 0.1).events.count == HapticLimits.maximumRepeats)
        let finish = FactoryRecipes["finish"]!.pattern.selecting(0.1...0.2)
        #expect(finish.events.count == 1 && abs(finish.events[0].time - 0.01) < 1e-9)
    }

    @Test func lessonLevelsAndOverrides() {
        var settings = LessonHaptics()
        let recipe = { (id: String) in FactoryRecipes[id] }
        #expect(settings.level == .subtle)
        for action in LessonAction.allCases {
            #expect(settings.pattern(for: action, recipe: recipe)?.problems.isEmpty == true)
        }
        settings.overrides[.correct] = "snap"
        #expect(settings.pattern(for: .correct, recipe: recipe) == FactoryRecipes["snap"]?.pattern)
        settings.overrides[.retry] = LessonHaptics.silentOverride
        #expect(settings.pattern(for: .retry, recipe: recipe) == nil)
        settings.level = .off
        #expect(LessonAction.allCases.allSatisfy { settings.pattern(for: $0, recipe: recipe) == nil })
    }
}
