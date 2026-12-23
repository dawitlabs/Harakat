public enum LessonHapticLevel: String, Codable, CaseIterable, Identifiable, Sendable {
    case off, subtle, standard, expressive

    public var id: String { rawValue }
    public var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
}

public enum LessonAction: String, Codable, CaseIterable, Identifiable, Sendable {
    case markPlaced, comparisonChanged, correct, retry, saved, completed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .markPlaced: "Mark placed"
        case .comparisonChanged: "Comparison changed"
        case .correct: "Correct answer"
        case .retry: "Try again"
        case .saved: "Example saved"
        case .completed: "Set finished"
        }
    }
}

public struct LessonHaptics: Codable, Equatable, Sendable {
    public var level: LessonHapticLevel = .subtle
    public var overrides: [LessonAction: String] = [:]

    public init() {}

    public static let silentOverride = "silent"

    public func pattern(for action: LessonAction, recipe: (String) -> HapticRecipe?) -> HapticPattern? {
        guard level != .off else { return nil }
        if let override = overrides[action] {
            return override == Self.silentOverride ? nil : recipe(override)?.pattern
        }
        return Self.defaultPattern(for: action, level: level)
    }

    static func defaultPattern(for action: LessonAction, level: LessonHapticLevel) -> HapticPattern? {
        let scale: Double
        switch level {
        case .off: return nil
        case .subtle: scale = 0.5
        case .standard: scale = 0.75
        case .expressive: scale = 1
        }
        let events: [HapticEvent]
        switch action {
        case .markPlaced: events = [.tap(0.6 * scale, 0.8)]
        case .comparisonChanged: events = [.tap(0.45 * scale, 0.5)]
        case .correct: events = [.tap(0.5 * scale, 0.45), .tap(at: 0.09, 0.8 * scale, 0.65)]
        case .retry: events = [.sustained(for: 0.12, 0.4 * scale, 0.05, attack: 0.3, release: 0.3)]
        case .saved: events = [.tap(0.55 * scale, 0.6)]
        case .completed:
            events = [.tap(0.35 * scale, 0.35), .tap(at: 0.11, 0.6 * scale, 0.6), .tap(at: 0.26, 0.9 * scale, 0.85)]
        }
        return HapticPattern(events)
    }
}
