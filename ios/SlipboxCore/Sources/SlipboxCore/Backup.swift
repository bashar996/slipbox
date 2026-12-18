// The backup file (handover sections 4 and 10): { app, version, exportedAt, d }.
// Import mirrors validateImport() and migrate() in logic/slipbox-core.js, working on raw JSON so a
// file from the web app (or an older one) is accepted and normalised exactly as the web app would.

import Foundation

public struct BackupEnvelope: Codable, Equatable, Sendable {
    public var app: String
    public var version: Int
    public var exportedAt: String
    public var d: Box
    public init(box: Box, exportedAt: Date) {
        app = "slipbox"; version = 2; d = box
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        self.exportedAt = f.string(from: exportedAt)
    }
}

/// Encodes a backup. Keys are sorted so the same box always gives the same bytes.
public func encodeBackup(_ box: Box, exportedAt: Date) throws -> Data {
    let e = JSONEncoder()
    e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    return try e.encode(BackupEnvelope(box: box, exportedAt: exportedAt))
}

/// "slipbox-2026-11-27.json"
public func backupFileName(on date: Date, calendar: Calendar = .current) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "slipbox-%04d-%02d-%02d.json", c.year!, c.month!, c.day!)
}

public enum ImportError: Error, Equatable, Sendable {
    case notJSON, noNotes, invalidId(String), duplicateId(String)
    /// The prototype's wording.
    public var english: String {
        switch self {
        case .notJSON: return "That file isn't valid JSON."
        case .noNotes: return "That file doesn't look like a Slipbox export: no notes found."
        case .invalidId(let id): return "Note ID \"\(id)\" isn't a valid Luhmann ID."
        case .duplicateId(let id): return "Two notes share the ID \(id)."
        }
    }
}

/// Parses and validates a backup file's bytes, then normalises it. `now` fills missing times, as mk() does.
public func importBackup(_ data: Data, now: Millis) -> Result<Box, ImportError> {
    guard let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else { return .failure(.notJSON) }
    return validateImport(obj, now: now)
}

/// validateImport(): accepts the envelope or a bare box.
public func validateImport(_ obj: Any, now: Millis) -> Result<Box, ImportError> {
    let root = obj as? [String: Any]
    let d = (root?["d"] as? [String: Any]) ?? root
    guard let d, let notes = d["notes"] as? [Any] else { return .failure(.noNotes) }
    for n in notes {
        guard let n = n as? [String: Any], let id = n["id"] as? String else {
            // The web app prints the offending value; a note without a string ID shows as "undefined".
            let raw = (n as? [String: Any])?["id"]
            return .failure(.invalidId(raw.map { "\($0)" } ?? "undefined"))
        }
        if !isValidId(id) { return .failure(.invalidId(id)) }
    }
    var seen = Set<String>()
    for n in notes { let id = (n as! [String: Any])["id"] as! String; if !seen.insert(id).inserted { return .failure(.duplicateId(id)) } }
    return .success(migrate(d, now: now))
}

/// migrate(): fills missing collections and fields, drops malformed links, upgrades old project shapes.
public func migrate(_ d: [String: Any], now: Millis) -> Box {
    func arr(_ k: String) -> [[String: Any]] { (d[k] as? [Any])?.compactMap { $0 as? [String: Any] } ?? [] }
    func str(_ o: [String: Any], _ k: String, _ def: String = "") -> String { o[k] as? String ?? (o[k].map { "\($0)" } ?? def) }
    func ms(_ o: [String: Any], _ k: String) -> Millis { (o[k] as? NSNumber)?.int64Value ?? now }
    func bool(_ o: [String: Any], _ k: String) -> Bool { (o[k] as? Bool) ?? ((o[k] as? NSNumber)?.boolValue ?? false) }

    let notes: [Note] = arr("notes").compactMap { n in
        guard let id = n["id"] as? String else { return nil }
        let links: [Link] = (n["links"] as? [Any])?.compactMap { l in
            guard let l = l as? [String: Any], let to = l["to"] as? String, !to.isEmpty else { return nil }
            return Link(to: to, reason: l["reason"] as? String ?? "", type: (l["type"] as? String).flatMap(LinkType.init(rawValue:)))
        } ?? []
        return Note(id: id, title: str(n, "title"), body: str(n, "body"), source: str(n, "source"), page: str(n, "page"),
                    links: links, ownWords: bool(n, "ownWords"), oneIdea: bool(n, "oneIdea"),
                    created: ms(n, "created"), edited: ms(n, "edited"), visited: ms(n, "visited"),
                    deleted: (n["deleted"] as? Bool) == true ? true : nil, deletedAt: (n["deletedAt"] as? NSNumber)?.int64Value,
                    prompt: n["prompt"] as? String)
    }
    let fleeting = arr("fleeting").map { Fleeting(id: str($0, "id"), text: str($0, "text"), origin: str($0, "origin"), ts: ms($0, "ts")) }
    let sources = arr("sources").map { Source(id: str($0, "id"), author: str($0, "author"), year: str($0, "year"), title: str($0, "title"), kind: str($0, "kind", "Book"), url: $0["url"] as? String) }
    let lit = arr("lit").map { LitNote(id: str($0, "id"), src: str($0, "src"), text: str($0, "text"), page: str($0, "page")) }
    let index = arr("index").map { IndexEntry(term: str($0, "term"), ids: ($0["ids"] as? [Any])?.compactMap { $0 as? String } ?? []) }
    let projects = arr("projects").map { p -> Project in
        let items: [ProjectItem]
        if let raw = p["items"] as? [Any] {
            items = raw.compactMap { i in
                guard let i = i as? [String: Any] else { return nil }
                if i["t"] as? String == "b" { return .bridge(text: i["text"] as? String ?? "") }
                return (i["id"] as? String).map { .note(id: $0) }
            }
        } else {
            items = ((p["ids"] as? [Any]) ?? []).compactMap { ($0 as? String).map { .note(id: $0) } }   // the oldest shape: a list of IDs
        }
        return Project(id: str(p, "id"), kind: str(p, "kind", "Essay"), title: str(p, "title"), items: items)
    }
    return Box(notes: notes, fleeting: fleeting, sources: sources, lit: lit, index: index, projects: projects)
}
