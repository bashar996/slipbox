// Search, project outlines and Markdown export (handover section 5).
// Reference: vOverlays (search) and vMisc (projects) in the prototype; boxMarkdown, projectMarkdown in core.

import Foundation

// MARK: Search

public struct SearchResults: Equatable, Sendable {
    public struct NoteHit: Equatable, Sendable {
        public enum Match: Int, Sendable { case exactId = 0, idPrefix, title, body }
        public var id: String
        public var match: Match
        /// For body matches: about 30 characters before the hit and 60 after, newlines flattened, wrapped in "…".
        public var snippet: String?
    }
    /// Empty query: the five most recently opened notes.
    public var recent: [String] = []
    public var notes: [NoteHit] = []
    public var sources: [String] = []
    public var lit: [String] = []
    public var indexTerms: [String] = []
}

/// Ranks exact ID, then ID prefix, then title, then body; ties in ID order; at most 8 notes.
/// Then up to 3 each of sources (title and author), literature notes and index terms. All matching is folded.
public func search(_ query: String, in box: Box) -> SearchResults {
    let live = box.liveNotes
    let q = fold(jsTrim(query))
    var r = SearchResults()
    if q.isEmpty {
        r.recent = live.enumerated().sorted { ($0.element.visited, -$0.offset) > ($1.element.visited, -$1.offset) }.prefix(5).map(\.element.id)
        return r
    }
    var scored: [(Note, SearchResults.NoteHit.Match, Int)] = []
    for n in live {
        let t = fold(n.title), b = fold(n.body)
        let m: SearchResults.NoteHit.Match? = n.id == q ? .exactId : n.id.hasPrefix(q) ? .idPrefix : t.contains(q) ? .title : b.contains(q) ? .body : nil
        if let m { scored.append((n, m, jsIndexOf(b, q))) }
    }
    scored.sort { $0.1.rawValue != $1.1.rawValue ? $0.1.rawValue < $1.1.rawValue : cmpId($0.0.id, $1.0.id) < 0 }
    r.notes = scored.prefix(8).map { n, m, bi in
        var snippet: String? = nil
        if m == .body {
            let flat = jsSlice(plain(n.body), max(0, bi - 30), bi + 60).replacingOccurrences(of: "\\n+", with: " ", options: .regularExpression)
            snippet = "…" + flat + "…"
        }
        return .init(id: n.id, match: m, snippet: snippet)
    }
    r.sources = box.sources.filter { fold($0.title + " " + $0.author).contains(q) }.prefix(3).map(\.id)
    r.lit = box.lit.filter { fold($0.text).contains(q) }.prefix(3).map(\.id)
    r.indexTerms = box.index.filter { fold($0.term).contains(q) }.prefix(3).map(\.term)
    return r
}

// MARK: Project outlines

public enum OutlineRow: Equatable, Sendable {
    /// A live note at `item` (its position in project.items).
    case note(item: Int, id: String)
    case bridge(item: Int, text: String)
    /// "Nothing connects a and b yet." Adding a bridge inserts it at `insertAt`.
    case gap(after: String, before: String, insertAt: Int)
    /// A note that was deleted from the box: a removable placeholder.
    case gone(item: Int, id: String)
}

public struct Outline: Equatable, Sendable {
    public var rows: [OutlineRow]
    public var noteCount: Int
    /// Words in note bodies and bridge text.
    public var words: Int
    public var gaps: Int
    /// "6 notes · ~412 words · 1 gap to bridge"
    public var metaEnglish: String {
        "\(noteCount) notes · ~\(words) words" + (gaps > 0 ? " · \(gaps) gap\(gaps > 1 ? "s" : "") to bridge" : "")
    }
}

/// Walks a project's items in order, adding a gap between consecutive notes that are not connected and have no bridge between them.
public func outline(_ p: Project, liveById: [String: Note]) -> Outline {
    var rows: [OutlineRow] = [], prev: String? = nil, bridged = false, gaps = 0
    for (k, it) in p.items.enumerated() {
        switch it {
        case .bridge(let text):
            rows.append(.bridge(item: k, text: text)); bridged = true
        case .note(let id):
            guard liveById[id] != nil else { rows.append(.gone(item: k, id: id)); continue }
            if let prev, !bridged, !connected(prev, id, byId: liveById) { gaps += 1; rows.append(.gap(after: prev, before: id, insertAt: k)) }
            rows.append(.note(item: k, id: id)); prev = id; bridged = false
        }
    }
    let words = p.items.reduce(0) { m, it in
        let text: String
        switch it { case .bridge(let t): text = t; case .note(let id): text = liveById[id]?.body ?? "" }
        return m + text.split(whereSeparator: { $0.isWhitespace }).count
    }
    return Outline(rows: rows, noteCount: p.items.filter { $0.noteId != nil }.count, words: words, gaps: gaps)
}

// MARK: Markdown

/// The whole box: notes in ID order, each with its body, source line and outgoing links with reasons.
public func boxMarkdown(_ d: Box) -> String {
    var md = "# Slip-box\n\n"
    for n in d.liveNotes {
        md += "## \(n.id) \(n.title.isEmpty ? "Untitled" : n.title)\n\n\(plain(n.body))\n\n"
        if let s = d.sources.first(where: { $0.id == n.source }) {
            md += "Source: \(s.author), *\(s.title)* (\(s.year))\(n.page.isEmpty ? "" : ", p. " + n.page)\n\n"
        }
        if !n.links.isEmpty { md += n.links.map { "- → \($0.to)\($0.reason.isEmpty ? "" : ": " + $0.reason)" }.joined(separator: "\n") + "\n\n" }
    }
    return md
}

/// A project as a draft: the title, each live note as a heading and body, bridges as paragraphs,
/// inline links as (2a), then the sources cited.
public func projectMarkdown(_ p: Project, _ d: Box) -> String {
    let byId = Dictionary(d.notes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    var md = "# \(p.title)\n\n"
    for it in p.items {
        switch it {
        case .bridge(let text): if !jsTrim(text).isEmpty { md += "\(jsTrim(text))\n\n" }
        case .note(let id):
            guard let n = byId[id], n.isLive else { continue }
            md += "## \(n.title)\n\n\(plain(n.body))\n\n"
        }
    }
    var citedIds: [String] = []
    for it in p.items { if let id = it.noteId, let n = byId[id], !n.source.isEmpty, !citedIds.contains(n.source) { citedIds.append(n.source) } }
    let cited = citedIds.compactMap { sid in d.sources.first { $0.id == sid } }
    if !cited.isEmpty { md += "## References\n\n" + cited.map { "- \($0.author) (\($0.year)). *\($0.title)*." }.joined(separator: "\n") + "\n" }
    return md
}

/// The export file name: the project title in lower case with hyphens, or draft.md.
public func projectFileName(_ p: Project) -> String {
    let cleaned = p.title.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "_" || $0 == "-" || $0 == " " }
    let s = jsTrim(String(String.UnicodeScalarView(cleaned))).split(whereSeparator: { $0 == " " }).joined(separator: "-").lowercased()
    return (s.isEmpty ? "draft" : s) + ".md"
}

// MARK: Tabletop writing (item 8)

/// Notes to pull into a draft at `position` (an index into `p.items`, where the next note would go):
/// first what follows the nearest note before it in the sequence (its children, then the notes after it
/// on its line), then notes it links to, then notes linking to it, then the notes after it in the box.
/// Notes already in the draft are left out. With no note before the position, the first notes of the box. In order, at most `limit`.
public func nextNotesForDraft(_ p: Project, at position: Int, liveNotes: [Note], limit: Int = 8) -> [Note] {
    let byId = Dictionary(liveNotes.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    let inDraft = Set(p.items.compactMap(\.noteId))
    let before = p.items.prefix(max(0, min(position, p.items.count))).compactMap(\.noteId).last { byId[$0] != nil }
    var out: [Note] = [], seen = inDraft
    func take(_ ids: [String]) {
        for id in ids where out.count < limit && !seen.contains(id) {
            guard let n = byId[id] else { continue }
            seen.insert(id); out.append(n)
        }
    }
    guard let anchor = before.flatMap({ byId[$0] }) else {
        take(liveNotes.map(\.id))
        return out
    }
    let parent = parentOf(anchor.id)
    take(liveNotes.filter { parentOf($0.id) == anchor.id }.map(\.id))
    take(liveNotes.filter { parentOf($0.id) == parent && cmpId($0.id, anchor.id) > 0 }.map(\.id))
    take(anchor.links.map(\.to))
    take(liveNotes.filter { n in n.links.contains { $0.to == anchor.id } }.map(\.id))
    take(liveNotes.filter { cmpId($0.id, anchor.id) > 0 }.map(\.id))
    return out
}
