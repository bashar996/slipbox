import Foundation
import SlipboxCore

/// Where the slip-box lives. Hidden behind a protocol so a database or sync engine can replace the
/// file later without touching the screens (handover section 10).
protocol BoxPersistence: Sendable {
    /// The saved box, or nil on first launch.
    func load(now: Millis) throws -> Box?
    func save(_ box: Box) throws
}

/// One JSON file in Application Support, in the backup envelope's format, written atomically.
struct FileBoxPersistence: BoxPersistence {
    let url: URL

    static func standard() -> FileBoxPersistence {
        let dir = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return FileBoxPersistence(url: dir.appending(path: "slipbox.json"))
    }

    func load(now: Millis) throws -> Box? {
        guard FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return nil }
        let data = try Data(contentsOf: url)
        switch importBackup(data, now: now) {
        case .success(let box): return box
        case .failure(let error): throw error
        }
    }

    func save(_ box: Box) throws {
        try encodeBackup(box, exportedAt: .now).write(to: url, options: [.atomic])
    }
}

/// Keeps the box in memory only. For previews and tests.
struct MemoryBoxPersistence: BoxPersistence {
    var initial: Box?
    func load(now: Millis) throws -> Box? { initial }
    func save(_ box: Box) throws {}
}
