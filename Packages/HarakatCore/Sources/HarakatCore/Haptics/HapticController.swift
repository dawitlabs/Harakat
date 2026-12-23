import Foundation
import Observation

@MainActor
public protocol HapticEngine: AnyObject {
    var supportsHaptics: Bool { get }
    var onReset: (() -> Void)? { get set }
    var onStop: ((String) -> Void)? { get set }

    func start() async throws
    func play(_ pattern: HapticPattern) throws
    func beginSustained(from control: LiveHapticControl, limit: Double) throws
    func update(_ control: LiveHapticControl) throws
    func stopPlayers()
    func shutDown()
}

public protocol HapticClock: Sendable {
    func now() -> Double
    func sleep(for seconds: Double) async throws
}

public struct MonotonicClock: HapticClock {
    public init() {}

    public func now() -> Double { ProcessInfo.processInfo.systemUptime }

    public func sleep(for seconds: Double) async throws {
        try await Task.sleep(for: .seconds(seconds))
    }
}

@MainActor
@Observable
public final class HapticController {
    public enum State: Equatable, Sendable {
        case unsupported, idle, starting, ready
        case failed(String)
    }

    public enum Result: Equatable, Sendable {
        case played, disabled, unsupported, silent, superseded, duplicate
        case failed(String)
    }

    public struct Playback: Equatable, Sendable {
        public let id: Int
        public let label: String
        public let startedAt: Double
        public let duration: Double
        public let isHold: Bool
    }

    public struct Diagnostics: Equatable, Sendable {
        public var requestedEvents = 0
        public var coldStart: Double?
        public var warmStart: Double?
        public var lastScheduling: Double?
        public var resets = 0
        public var errors: [String] = []
    }

    public private(set) var state: State
    public private(set) var playback: Playback?
    public private(set) var diagnostics = Diagnostics()

    public var isEnabled: Bool {
        didSet { if !isEnabled { stop() } }
    }

    public var isSuspended = false {
        didSet { if isSuspended { stop() } }
    }

    @ObservationIgnored private let engine: any HapticEngine
    @ObservationIgnored private let clock: any HapticClock
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var lastInteraction: UUID?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored private var pendingControl: LiveHapticControl?

    public init(engine: any HapticEngine, clock: any HapticClock = MonotonicClock(), isEnabled: Bool = true) {
        self.engine = engine
        self.clock = clock
        self.isEnabled = isEnabled
        state = engine.supportsHaptics ? .idle : .unsupported
        engine.onReset = { [weak self] in self?.engineDidReset() }
        engine.onStop = { [weak self] reason in self?.engineDidStop(reason) }
    }

    public var canPlay: Bool { isEnabled && !isSuspended && state != .unsupported }

    @discardableResult
    public func play(_ pattern: HapticPattern, label: String, interaction: UUID? = nil) async -> Result {
        if let interaction {
            guard interaction != lastInteraction else { return .duplicate }
            lastInteraction = interaction
        }
        let audible = pattern.audible
        if let blocked = blockedResult { return blocked }
        guard audible.problems.isEmpty else { return .failed(audible.problems.joined(separator: " ")) }
        guard !audible.isSilent else { return .silent }

        let limited = audible.duration > HapticLimits.previewSeconds
            ? audible.selecting(0...HapticLimits.previewSeconds) : audible
        return await run(label: label, duration: limited.duration, isHold: false) {
            try engine.play(limited)
            diagnostics.requestedEvents += limited.events.count
        }
    }

    @discardableResult
    public func beginHold(intensity: Double, sharpness: Double) async -> Result {
        if let blocked = blockedResult { return blocked }
        pendingControl = LiveHapticControl(intensity: intensity, sharpness: sharpness)
        return await run(label: "Touch pad", duration: HapticLimits.holdSeconds, isHold: true) {
            let control = pendingControl ?? LiveHapticControl(intensity: intensity, sharpness: sharpness)
            try engine.beginSustained(from: control, limit: HapticLimits.holdSeconds)
            diagnostics.requestedEvents += 1
        }
    }

    public func updateHold(intensity: Double, sharpness: Double) {
        let control = LiveHapticControl(intensity: intensity, sharpness: sharpness)
        guard control != pendingControl else { return }
        pendingControl = control
        guard playback?.isHold == true else { return }
        do {
            try engine.update(control)
        } catch {
            fail(error)
        }
    }

    public func stop() {
        generation += 1
        expiry?.cancel()
        expiry = nil
        pendingControl = nil
        if playback != nil || state == .ready { engine.stopPlayers() }
        playback = nil
    }

    public func shutDown() {
        stop()
        engine.shutDown()
        if state != .unsupported { state = .idle }
    }

    private var blockedResult: Result? {
        if state == .unsupported { return .unsupported }
        return isEnabled && !isSuspended ? nil : .disabled
    }

    private func run(label: String, duration: Double, isHold: Bool, _ body: () throws -> Void) async -> Result {
        let held = pendingControl
        stop()
        if isHold { pendingControl = held }
        let mine = generation
        let requestedAt = clock.now()
        do {
            try await startIfNeeded()
            guard mine == generation else { return .superseded }
            if let blocked = blockedResult { return blocked }
            try body()
        } catch {
            guard mine == generation else { return .superseded }
            fail(error)
            return .failed(error.localizedDescription)
        }
        let startedAt = clock.now()
        diagnostics.lastScheduling = startedAt - requestedAt
        playback = Playback(id: mine, label: label, startedAt: startedAt, duration: duration, isHold: isHold)
        scheduleExpiry(of: mine, after: duration)
        return .played
    }

    private func startIfNeeded() async throws {
        guard state != .ready else { return }
        let isCold = diagnostics.coldStart == nil
        let began = clock.now()
        state = .starting
        try await engine.start()
        state = .ready
        let elapsed = clock.now() - began
        if isCold { diagnostics.coldStart = elapsed } else { diagnostics.warmStart = elapsed }
    }

    private func scheduleExpiry(of id: Int, after seconds: Double) {
        expiry = Task { [weak self, clock] in
            try? await clock.sleep(for: seconds)
            guard !Task.isCancelled, let self, self.generation == id else { return }
            self.stop()
        }
    }

    private func engineDidReset() {
        diagnostics.resets += 1
        generation += 1
        expiry?.cancel()
        playback = nil
        pendingControl = nil
        state = .idle
    }

    private func engineDidStop(_ reason: String) {
        generation += 1
        expiry?.cancel()
        playback = nil
        pendingControl = nil
        if state != .unsupported { state = .idle }
        note(reason)
    }

    private func fail(_ error: any Error) {
        generation += 1
        expiry?.cancel()
        playback = nil
        pendingControl = nil
        state = .failed(error.localizedDescription)
        note(error.localizedDescription)
    }

    private func note(_ message: String) {
        diagnostics.errors = Array((diagnostics.errors + [message]).suffix(5))
    }
}
