import Foundation

/// Reads and writes the data file, keeping one backup per day for the last 14 days.
public struct BoardFile: Sendable {
    public let folder: URL
    public init(folder: URL) { self.folder = folder }

    public var file: URL { folder.appendingPathComponent("tasks.json") }
    private var backups: URL { folder.appendingPathComponent("Backups") }

    public enum Loaded: Equatable {
        case fresh
        case ok(Board)
        /// The main file was unreadable. It was set aside, and the newest good backup is used if there is one.
        case recovered(Board?, damagedFile: URL)
    }

    public func load() throws -> Loaded {
        guard FileManager.default.fileExists(atPath: file.path) else { return .fresh }
        // A read failure is thrown, not treated as damage, so good data is never replaced.
        let data = try Data(contentsOf: file)
        if let board = decode(data) { return .ok(board) }
        let aside = folder.appendingPathComponent("tasks-damaged-\(Int(Date().timeIntervalSince1970)).json")
        try FileManager.default.moveItem(at: file, to: aside)
        let good = backupFiles().reversed().lazy
            .compactMap { try? Data(contentsOf: $0) }
            .compactMap { decode($0) }.first
        return .recovered(good, damagedFile: aside)
    }

    public func save(_ board: Board, today: Day) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: backups, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(board)
        let backup = backups.appendingPathComponent("\(today).json")
        if !fm.fileExists(atPath: backup.path), fm.fileExists(atPath: file.path) {
            try fm.copyItem(at: file, to: backup)
            for old in backupFiles().dropLast(14) { try? fm.removeItem(at: old) }
        }
        try data.write(to: file, options: .atomic)
    }

    private func decode(_ data: Data) -> Board? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Board.self, from: data)
    }

    private func backupFiles() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: backups, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
