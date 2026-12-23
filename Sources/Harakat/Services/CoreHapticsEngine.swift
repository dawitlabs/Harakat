import CoreHaptics
import HarakatCore

final class CoreHapticsEngine: HapticEngine {
    let supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    var onReset: (() -> Void)?
    var onStop: ((String) -> Void)?

    private var engine: CHHapticEngine?
    private var player: (any CHHapticPatternPlayer)?

    func start() async throws {
        let engine = try engine ?? makeEngine()
        self.engine = engine
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            engine.start { @Sendable error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            }
        }
    }

    func play(_ pattern: HapticPattern) throws {
        guard let engine else { return }
        let next = try engine.makePlayer(with: Self.makePattern(pattern))
        try next.start(atTime: CHHapticTimeImmediate)
        player = next
    }

    func beginSustained(from control: LiveHapticControl, limit: Double) throws {
        guard let engine else { return }
        let event = HapticEvent.sustained(
            for: limit, LiveHapticControl.baseIntensity, LiveHapticControl.baseSharpness
        )
        let pattern = try CHHapticPattern(events: [Self.makeEvent(event)], parameters: Self.parameters(control))
        let next = try engine.makePlayer(with: pattern)
        try next.start(atTime: CHHapticTimeImmediate)
        player = next
    }

    func update(_ control: LiveHapticControl) throws {
        try player?.sendParameters(Self.parameters(control), atTime: CHHapticTimeImmediate)
    }

    func stopPlayers() {
        try? player?.cancel()
        player = nil
    }

    func shutDown() {
        player = nil
        engine?.stop(completionHandler: nil)
    }

    private func makeEngine() throws -> CHHapticEngine {
        let engine = try CHHapticEngine()
        engine.isAutoShutdownEnabled = true
        engine.resetHandler = { @Sendable [weak self] in
            Task { @MainActor in
                self?.player = nil
                self?.onReset?()
            }
        }
        engine.stoppedHandler = { @Sendable [weak self] reason in
            let message = Self.describe(reason)
            Task { @MainActor in
                self?.player = nil
                self?.onStop?(message)
            }
        }
        return engine
    }

    private static func parameters(_ control: LiveHapticControl) -> [CHHapticDynamicParameter] {
        [
            CHHapticDynamicParameter(
                parameterID: .hapticIntensityControl, value: Float(control.intensityMultiplier), relativeTime: 0
            ),
            CHHapticDynamicParameter(
                parameterID: .hapticSharpnessControl, value: Float(control.sharpnessOffset), relativeTime: 0
            ),
        ]
    }

    private static func makePattern(_ pattern: HapticPattern) throws -> CHHapticPattern {
        let curves = pattern.curves.flatMap { $0.split() }.map { curve in
            CHHapticParameterCurve(
                parameterID: curve.parameter == .intensityMultiplier ? .hapticIntensityControl : .hapticSharpnessControl,
                controlPoints: curve.points.map { point in
                    CHHapticParameterCurve.ControlPoint(relativeTime: point.time, value: Float(point.value))
                },
                relativeTime: curve.time
            )
        }
        return try CHHapticPattern(events: pattern.events.map(makeEvent), parameterCurves: curves)
    }

    private static func makeEvent(_ event: HapticEvent) -> CHHapticEvent {
        let type: CHHapticEvent.EventType
        var values: [(CHHapticEvent.ParameterID, Double)]
        switch event.kind {
        case .tap:
            type = .hapticTransient
            values = [(.hapticIntensity, event.intensity), (.hapticSharpness, event.sharpness)]
        case .sustained:
            type = .hapticContinuous
            values = [(.hapticIntensity, event.intensity), (.hapticSharpness, event.sharpness)]
        case .tone:
            type = .audioContinuous
            values = [(.audioVolume, event.intensity), (.audioPitch, event.sharpness * 2 - 1)]
        }
        if event.kind != .tap {
            values += [
                (.attackTime, event.attack), (.decayTime, event.decay),
                (.releaseTime, event.release), (.sustained, event.sustains ? 1 : 0),
            ]
        }
        let capabilities = CHHapticEngine.capabilitiesForHardware()
        let parameters = values.map { id, value in
            let limits = try? capabilities.attributes(forEventParameter: id, eventType: type)
            let lower = limits?.minValue ?? -1
            let upper = limits?.maxValue ?? 1
            return CHHapticEventParameter(parameterID: id, value: min(upper, max(lower, Float(value))))
        }
        guard event.kind != .tap else {
            return CHHapticEvent(eventType: type, parameters: parameters, relativeTime: event.time)
        }
        return CHHapticEvent(
            eventType: type, parameters: parameters, relativeTime: event.time, duration: event.duration
        )
    }

    private nonisolated static func describe(_ reason: CHHapticEngine.StoppedReason) -> String {
        switch reason {
        case .audioSessionInterrupt: "Another app or a call interrupted haptics."
        case .applicationSuspended: "Haptics paused in the background."
        case .idleTimeout: "The haptic engine went idle."
        case .notifyWhenFinished: "The pattern finished."
        case .engineDestroyed: "The haptic engine closed."
        case .gameControllerDisconnect: "The controller disconnected."
        case .systemError: "iOS stopped the haptic engine."
        @unknown default: "The haptic engine stopped."
        }
    }
}
