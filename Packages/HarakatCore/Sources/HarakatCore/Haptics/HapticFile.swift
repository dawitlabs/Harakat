import Foundation

public enum HapticFileProblem: Error, Equatable, Sendable {
    case tooLarge(Int)
    case notHapticFile
    case unsupportedVersion(String)
    case unsupported(entry: Int, what: String)
    case invalidNumber(entry: Int, field: String)
    case invalidPattern([String])

    public var guidance: String {
        switch self {
        case .tooLarge(let bytes):
            "This file is \(bytes / 1024) KB. The limit is \(HapticLimits.maximumFileBytes / 1024) KB. Shorten the pattern and export it again."
        case .notHapticFile:
            "This isn’t a haptic pattern file. Choose a file that ends in .ahap."
        case .unsupportedVersion(let version):
            "This pattern uses version \(version). Harakat reads version 1."
        case .unsupported(let entry, let what):
            "Entry \(entry) uses \(what), which Harakat can’t play. Remove it in the app that made the file, then import again."
        case .invalidNumber(let entry, let field):
            "Entry \(entry) has a missing or unusable \(field). Correct it, then import again."
        case .invalidPattern(let problems):
            problems.joined(separator: " ")
        }
    }
}

public enum HapticFile {
    private static let eventTypes: [String: HapticEvent.Kind] = [
        "HapticTransient": .tap, "HapticContinuous": .sustained, "AudioContinuous": .tone,
    ]
    private static let curveTypes: [String: HapticCurve.Parameter] = [
        "HapticIntensityControl": .intensityMultiplier, "HapticSharpnessControl": .sharpnessOffset,
    ]

    public static func export(_ pattern: HapticPattern, name: String) throws -> Data {
        let playable = pattern.audible
        guard playable.problems.isEmpty else { throw HapticFileProblem.invalidPattern(playable.problems) }
        let events = playable.events.sorted { $0.time < $1.time }.map { ["Event": eventEntry($0)] as [String: Any] }
        let curves = playable.curves.flatMap { $0.split() }.map { ["ParameterCurve": curveEntry($0)] as [String: Any] }
        let root: [String: Any] = [
            "Version": 1.0,
            "Metadata": ["Project": "Harakat", "Description": name],
            "Pattern": events + curves,
        ]
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    public static func read(_ data: Data) throws(HapticFileProblem) -> HapticPattern {
        guard data.count <= HapticLimits.maximumFileBytes else { throw .tooLarge(data.count) }
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = root["Pattern"] as? [[String: Any]]
        else { throw .notHapticFile }
        if let version = root["Version"] as? NSNumber, version.doubleValue != 1 {
            throw .unsupportedVersion(String(format: "%g", version.doubleValue))
        }

        var pattern = HapticPattern([])
        for (index, entry) in entries.enumerated() {
            let number = index + 1
            guard entry.count == 1, let key = entry.keys.first, let body = entry[key] as? [String: Any] else {
                throw .unsupported(entry: number, what: "an unknown layout")
            }
            switch key {
            case "Event": pattern.events.append(try event(from: body, number: number))
            case "ParameterCurve": pattern.curves.append(try curve(from: body, number: number))
            default: throw .unsupported(entry: number, what: "“\(key)”")
            }
        }
        let problems = pattern.problems
        guard problems.isEmpty else { throw .invalidPattern(problems) }
        return pattern
    }

    private static func eventEntry(_ event: HapticEvent) -> [String: Any] {
        var parameters: [String: Double]
        switch event.kind {
        case .tap, .sustained: parameters = ["HapticIntensity": event.intensity, "HapticSharpness": event.sharpness]
        case .tone: parameters = ["AudioVolume": event.intensity, "AudioPitch": event.sharpness * 2 - 1]
        }
        if event.kind != .tap {
            parameters["AttackTime"] = event.attack
            parameters["DecayTime"] = event.decay
            parameters["ReleaseTime"] = event.release
            parameters["Sustained"] = event.sustains ? 1 : 0
        }
        var body: [String: Any] = [
            "Time": event.time,
            "EventType": eventTypes.first { $0.value == event.kind }?.key ?? "HapticTransient",
            "EventParameters": parameters.sorted { $0.key < $1.key }.map {
                ["ParameterID": $0.key, "ParameterValue": $0.value] as [String: Any]
            },
        ]
        if event.kind != .tap { body["EventDuration"] = event.duration }
        return body
    }

    private static func curveEntry(_ curve: HapticCurve) -> [String: Any] {
        [
            "ParameterID": curveTypes.first { $0.value == curve.parameter }?.key ?? "HapticIntensityControl",
            "Time": curve.time,
            "ParameterCurveControlPoints": curve.points.map { ["Time": $0.time, "ParameterValue": $0.value] },
        ]
    }

    private static func event(from body: [String: Any], number: Int) throws(HapticFileProblem) -> HapticEvent {
        guard let type = body["EventType"] as? String else {
            throw .invalidNumber(entry: number, field: "event type")
        }
        guard body["EventWaveformPath"] == nil, type != "AudioCustom" else {
            throw .unsupported(entry: number, what: "a separate sound file")
        }
        guard let kind = eventTypes[type] else { throw .unsupported(entry: number, what: "“\(type)”") }

        var event = HapticEvent(
            kind: kind, time: try self.number(body["Time"], number, "time"), intensity: 1, sharpness: 0.5
        )
        if kind != .tap { event.duration = try self.number(body["EventDuration"], number, "duration") }
        for parameter in body["EventParameters"] as? [[String: Any]] ?? [] {
            guard let name = parameter["ParameterID"] as? String else {
                throw .invalidNumber(entry: number, field: "parameter name")
            }
            let value = try self.number(parameter["ParameterValue"], number, name)
            switch (name, kind) {
            case ("HapticIntensity", .tap), ("HapticIntensity", .sustained), ("AudioVolume", .tone): event.intensity = value
            case ("HapticSharpness", .tap), ("HapticSharpness", .sustained): event.sharpness = value
            case ("AudioPitch", .tone): event.sharpness = (value + 1) / 2
            case ("AttackTime", _): event.attack = value
            case ("DecayTime", _): event.decay = value
            case ("ReleaseTime", _): event.release = value
            case ("Sustained", _): event.sustains = value >= 0.5
            default: throw .unsupported(entry: number, what: "“\(name)”")
            }
        }
        return event
    }

    private static func curve(from body: [String: Any], number: Int) throws(HapticFileProblem) -> HapticCurve {
        guard let name = body["ParameterID"] as? String, let parameter = curveTypes[name] else {
            throw .unsupported(entry: number, what: "“\(body["ParameterID"] as? String ?? "an unnamed curve")”")
        }
        guard let rawPoints = body["ParameterCurveControlPoints"] as? [[String: Any]] else {
            throw .invalidNumber(entry: number, field: "list of curve points")
        }
        var points: [HapticCurve.Point] = []
        for point in rawPoints {
            points.append(.init(
                try self.number(point["Time"], number, "point time"),
                try self.number(point["ParameterValue"], number, "point value")
            ))
        }
        return HapticCurve(parameter, at: try self.number(body["Time"], number, "time"), points: points)
    }

    private static func number(_ value: Any?, _ entry: Int, _ field: String) throws(HapticFileProblem) -> Double {
        guard let number = value as? NSNumber, number.doubleValue.isFinite else {
            throw .invalidNumber(entry: entry, field: field)
        }
        return number.doubleValue
    }
}
