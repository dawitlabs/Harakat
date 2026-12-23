import Foundation

public enum Appearance: String, Codable, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    public var id: String { rawValue }
}

public enum Destination: String, Codable, CaseIterable, Identifiable, Sendable {
    case lessons, saved, review, pronunciation, progress, hapticsLab
    public var id: String { rawValue }
}

public struct Preferences: Codable, Equatable, Sendable {
    public static let maximumPins = 2

    public var appearance: Appearance = .system
    public var showsRomanisation = true
    public var showsHints = true
    public var speechRate = 0.4
    public var usesDeviceVoice = false
    public var hapticsEnabled = true
    public var lessonHaptics = LessonHaptics()
    public var rhythmStyle: SoundRhythm.Style = .subtle
    public var soundLensRecipe: String?
    public var pinned: [Destination] = [.lessons, .review]
    /// Optional, so progress saved before reminders existed still opens.
    public var reminder: ReminderTime?

    public init() {}

    public mutating func togglePin(_ destination: Destination) {
        if let index = pinned.firstIndex(of: destination) {
            pinned.remove(at: index)
        } else if pinned.count < Self.maximumPins {
            pinned.append(destination)
        }
    }
}

public struct Notebook: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var itemIDs: [String]
    public var sessionIDs: [UUID]
    public let createdAt: Date

    public init(id: UUID = UUID(), name: String, itemIDs: [String] = [], sessionIDs: [UUID] = [], createdAt: Date) {
        self.id = id
        self.name = name
        self.itemIDs = itemIDs
        self.sessionIDs = sessionIDs
        self.createdAt = createdAt
    }
}

public struct PersonalNote: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var text: String
    public let createdAt: Date

    public init(id: UUID = UUID(), text: String, createdAt: Date) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
    }
}

public struct ContentIssue: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let itemID: String
    public let text: String
    public let createdAt: Date

    public init(id: UUID = UUID(), itemID: String, text: String, createdAt: Date) {
        self.id = id
        self.itemID = itemID
        self.text = text
        self.createdAt = createdAt
    }
}

public struct HapticNote: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let subject: String
    public let answer: String
    public let createdAt: Date

    public init(id: UUID = UUID(), subject: String, answer: String, createdAt: Date) {
        self.id = id
        self.subject = subject
        self.answer = answer
        self.createdAt = createdAt
    }
}

public struct AppState: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version = Self.currentVersion
    public internal(set) var sessions: [PracticeSession] = []
    public internal(set) var attempts: [Attempt] = []
    public internal(set) var review = ReviewBook()
    public var activeSessionID: UUID?
    public var savedItems: [String] = []
    public var notebooks: [Notebook] = []
    public var notes: [PersonalNote] = []
    public var issues: [ContentIssue] = []
    public var recipes: [HapticRecipe] = []
    public var recipeBeats: [String: [Double]] = [:]
    public var favouriteRecipes: [String] = []
    public var hapticNotes: [HapticNote] = []
    public var preferences = Preferences()

    public init() {}

    public var hasPractised: Bool { !attempts.isEmpty }

    public func session(_ id: UUID?) -> PracticeSession? { sessions.first { $0.id == id } }

    public mutating func store(_ session: PracticeSession) {
        guard !session.isPrivate else { return }
        if let index = sessions.firstIndex(where: { $0.id == session.id }) {
            sessions[index] = session
        } else {
            sessions.append(session)
        }
    }

    public mutating func commit(_ attempt: Attempt, session: PracticeSession, today: LocalDay) {
        guard !session.isPrivate, !attempts.contains(where: { $0.id == attempt.id }) else { return }
        store(session)
        attempts.append(attempt)
        if attempt.isFirstTry, attempt.isScored {
            review.recordFirstTry(itemID: attempt.itemID, correct: attempt.isCorrect, on: today)
        }
    }

    public mutating func update(_ id: UUID, _ change: (inout PracticeSession) -> Void) {
        guard let index = sessions.firstIndex(where: { $0.id == id }) else { return }
        change(&sessions[index])
    }

    public mutating func deleteSession(_ id: UUID) {
        sessions.removeAll { $0.id == id }
        for index in notebooks.indices { notebooks[index].sessionIDs.removeAll { $0 == id } }
        if activeSessionID == id { activeSessionID = nil }
    }

    public mutating func toggleSaved(_ itemID: String) {
        if let index = savedItems.firstIndex(of: itemID) {
            savedItems.remove(at: index)
        } else {
            savedItems.insert(itemID, at: 0)
        }
    }

    public mutating func resetProgress() {
        sessions = []
        attempts = []
        review.reset()
        activeSessionID = nil
        for index in notebooks.indices { notebooks[index].sessionIDs = [] }
    }

    public func recipe(_ id: String) -> HapticRecipe? {
        recipes.first { $0.id == id } ?? FactoryRecipes[id]
    }
}
