// The six collections that make up a slip-box (handover section 4).
// Coding keys match the web app exactly, so a backup moves between the two apps unchanged.
// Times are milliseconds since 1970, as in the web app.

import Foundation

/// Milliseconds since 1970.
public typealias Millis = Int64

public struct Link: Codable, Equatable, Hashable, Sendable {
    /// The ID of the note this link points to.
    public var to: String
    /// Why the link is interesting. Empty when not given yet.
    public var reason: String
    /// What kind of link it is, if the user said. Optional: old links, and most new ones, have none.
    public var type: LinkType?
    public init(to: String, reason: String = "", type: LinkType? = nil) { self.to = to; self.reason = reason; self.type = type }

    private enum CodingKeys: String, CodingKey { case to, reason, type }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        to = try c.decode(String.self, forKey: .to)
        reason = try c.decodeIfPresent(String.self, forKey: .reason) ?? ""
        // A type this version doesn't know (from a newer app) reads as untyped rather than failing the note.
        type = (try? c.decodeIfPresent(String.self, forKey: .type)).flatMap { $0.flatMap(LinkType.init(rawValue:)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(to, forKey: .to)
        try c.encode(reason, forKey: .reason)
        // Untyped links are written exactly as before, with no `type` key.
        try c.encodeIfPresent(type, forKey: .type)
    }
}

/// The optional kind of a link. Stored as these raw values by both apps (desktop/src/core.js LINK_TYPES).
public enum LinkType: String, Codable, CaseIterable, Sendable {
    case supports, contradicts, extends, example
}

public struct Note: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var title: String
    /// May hold inline links written `[[2a]]`.
    public var body: String
    /// A `Source.id`, or empty.
    public var source: String
    public var page: String
    public var links: [Link]
    public var ownWords: Bool
    public var oneIdea: Bool
    public var created: Millis
    public var edited: Millis
    public var visited: Millis
    /// A deleted note stays in the box with its ID reserved.
    public var deleted: Bool?
    public var deletedAt: Millis?
    /// Exists only while answering a thinking prompt; removed when editing ends.
    public var prompt: String?

    public var isLive: Bool { deleted != true }

    /// The web app's `mk()`: every field defaulted, times set to `now`.
    public init(id: String, title: String = "", body: String = "", source: String = "", page: String = "",
                links: [Link] = [], ownWords: Bool = false, oneIdea: Bool = false,
                created: Millis, edited: Millis, visited: Millis,
                deleted: Bool? = nil, deletedAt: Millis? = nil, prompt: String? = nil) {
        self.id = id; self.title = title; self.body = body; self.source = source; self.page = page
        self.links = links; self.ownWords = ownWords; self.oneIdea = oneIdea
        self.created = created; self.edited = edited; self.visited = visited
        self.deleted = deleted; self.deletedAt = deletedAt; self.prompt = prompt
    }
}

public struct Fleeting: Codable, Equatable, Sendable, Identifiable {
    /// `f` plus a timestamp.
    public var id: String
    public var text: String
    /// A label such as Mobile, Mobile · voice, Web clip, Literature note.
    public var origin: String
    public var ts: Millis
    public init(id: String, text: String, origin: String, ts: Millis) { self.id = id; self.text = text; self.origin = origin; self.ts = ts }
}

public struct Source: Codable, Equatable, Sendable, Identifiable {
    public static let kinds = ["Book", "Paper", "Article", "Report", "Talk", "Podcast"]
    public var id: String
    public var author: String
    /// A string, possibly empty.
    public var year: String
    public var title: String
    public var kind: String
    /// An optional web address (always http or https once saved). Absent rather than empty, so items
    /// written before the field existed compare equal.
    public var url: String?
    public init(id: String, author: String, year: String, title: String, kind: String, url: String? = nil) {
        self.id = id; self.author = author; self.year = year; self.title = title; self.kind = kind
        self.url = (url?.isEmpty ?? true) ? nil : url
    }
}

public struct LitNote: Codable, Equatable, Sendable, Identifiable {
    /// `L-` plus the next number.
    public var id: String
    public var src: String
    public var text: String
    public var page: String
    public init(id: String, src: String, text: String, page: String) { self.id = id; self.src = src; self.text = text; self.page = page }
}

public struct IndexEntry: Codable, Equatable, Sendable {
    public var term: String
    public var ids: [String]
    public init(term: String, ids: [String]) { self.term = term; self.ids = ids }
}

/// One row of a project's outline: a note, or bridge text written in the user's voice.
public enum ProjectItem: Codable, Equatable, Sendable {
    case note(id: String)
    case bridge(text: String)

    private enum CodingKeys: String, CodingKey { case t, id, text }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if try c.decode(String.self, forKey: .t) == "b" { self = .bridge(text: try c.decodeIfPresent(String.self, forKey: .text) ?? "") }
        else { self = .note(id: try c.decode(String.self, forKey: .id)) }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .note(let id): try c.encode("n", forKey: .t); try c.encode(id, forKey: .id)
        case .bridge(let text): try c.encode("b", forKey: .t); try c.encode(text, forKey: .text)
        }
    }
    public var noteId: String? { if case .note(let id) = self { return id }; return nil }
}

public struct Project: Codable, Equatable, Sendable, Identifiable {
    public static let kinds = ["Essay", "Article", "Talk", "Workshop", "Thesis chapter", "Book chapter"]
    public var id: String
    public var kind: String
    public var title: String
    public var items: [ProjectItem]
    public init(id: String, kind: String, title: String, items: [ProjectItem]) { self.id = id; self.kind = kind; self.title = title; self.items = items }
}

/// A whole slip-box: the `d` object of the web app.
public struct Box: Codable, Equatable, Sendable {
    public var notes: [Note]
    public var fleeting: [Fleeting]
    public var sources: [Source]
    public var lit: [LitNote]
    public var index: [IndexEntry]
    public var projects: [Project]

    public init(notes: [Note] = [], fleeting: [Fleeting] = [], sources: [Source] = [], lit: [LitNote] = [], index: [IndexEntry] = [], projects: [Project] = []) {
        self.notes = notes; self.fleeting = fleeting; self.sources = sources; self.lit = lit; self.index = index; self.projects = projects
    }
    /// The web app's `EMPTY()`.
    public static let empty = Box()

    /// Notes that are not deleted, in Luhmann order.
    public var liveNotes: [Note] { notes.filter(\.isLive).sorted { cmpId($0.id, $1.id) < 0 } }
    /// Live notes by ID.
    public var liveById: [String: Note] { Dictionary(liveNotes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a }) }
}

/// Preferences sit outside the box (handover section 4).
public enum CoachingLevel: String, Codable, Sendable, CaseIterable { case strong, light, off }
public enum Appearance: String, Codable, Sendable, CaseIterable { case system, light, dark }
public enum AppLanguage: String, Codable, Sendable, CaseIterable { case en, ar }
