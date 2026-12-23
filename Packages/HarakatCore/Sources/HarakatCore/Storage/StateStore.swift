import Foundation

public protocol StateStore: Sendable {
    func load() async throws -> StateLoad
    func save(_ state: AppState) async throws
}

public struct StateLoad: Equatable, Sendable {
    public enum Origin: Equatable, Sendable { case fresh, saved, recoveredFromBackup, startedOver }

    public let state: AppState
    public let origin: Origin
}

public enum StateStoreProblem: Error, Equatable, Sendable {
    case madeByNewerVersion(Int)
    case saveBeforeLoad
}

public actor FileStateStore: StateStore {
    private struct Header: Decodable { let version: Int }

    private let file: URL
    private let backup: URL
    private let write: @Sendable (Data, URL) throws -> Void
    private var hasLoaded = false

    public init(
        directory: URL,
        write: @escaping @Sendable (Data, URL) throws -> Void = { try $0.write(to: $1, options: .atomic) }
    ) {
        file = directory.appending(path: "progress.json")
        backup = directory.appending(path: "progress.backup.json")
        self.write = write
    }

    public func load() throws -> StateLoad {
        hasLoaded = false
        let loaded = try read()
        hasLoaded = true
        return loaded
    }

    private func read() throws -> StateLoad {
        let manager = FileManager.default
        try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let hasFile = manager.fileExists(atPath: file.path)
        if hasFile, let state = try decode(file) { return StateLoad(state: state, origin: .saved) }
        if manager.fileExists(atPath: backup.path), let state = try decode(backup) {
            if hasFile { try setAsideDamagedFile() }
            return StateLoad(state: state, origin: .recoveredFromBackup)
        }
        guard hasFile else { return StateLoad(state: AppState(), origin: .fresh) }
        try setAsideDamagedFile()
        return StateLoad(state: AppState(), origin: .startedOver)
    }

    public func save(_ state: AppState) throws {
        guard hasLoaded else { throw StateStoreProblem.saveBeforeLoad }
        let data = try Self.encode(state)
        let manager = FileManager.default
        if manager.fileExists(atPath: file.path) {
            let previous = try Data(contentsOf: file)
            try write(previous, backup)
        }
        try write(data, file)
    }

    static func encode(_ state: AppState) throws -> Data {
        try JSONEncoder().encode(state)
    }

    public static func exportFile(_ state: AppState) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(state)
    }

    private func decode(_ url: URL) throws -> AppState? {
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        if let header = try? decoder.decode(Header.self, from: data), header.version > AppState.currentVersion {
            throw StateStoreProblem.madeByNewerVersion(header.version)
        }
        return try? decoder.decode(AppState.self, from: data)
    }

    private func setAsideDamagedFile() throws {
        let stamp = Int(Date().timeIntervalSince1970)
        let aside = file.deletingLastPathComponent().appending(path: "progress.damaged-\(stamp).json")
        try FileManager.default.moveItem(at: file, to: aside)
    }
}
