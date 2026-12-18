// Highlights import (build list item 13): Kindle (the app's exported notebook, or My Clippings.txt),
// Readwise (its export API's JSON) and PDF highlights (read by PDFKit in the app) become inbox slips,
// with one literature note per book listing them with their pages. Nothing becomes a permanent note
// until it is written. Highlights already in the box are skipped.

import Foundation

public struct Highlight: Equatable, Sendable, Identifiable {
    public var text: String
    /// A page number or label; empty when only a Kindle location is known.
    public var page: String
    /// The reader's own note on it, if any.
    public var note: String
    public var id: String { normalizedQuote(text) }
    public init(text: String, page: String = "", note: String = "") { self.text = text; self.page = page; self.note = note }
}

public struct HighlightBook: Equatable, Sendable, Identifiable {
    public var title: String
    public var author: String
    /// Where it came from: Kindle, Readwise, PDF.
    public var origin: String
    public var highlights: [Highlight]
    public var id: String { origin + "|" + title.lowercased() }
    public init(title: String, author: String, origin: String, highlights: [Highlight]) {
        self.title = title; self.author = author; self.origin = origin; self.highlights = highlights
    }
}

/// The text a duplicate is judged by: lower case, quote marks and punctuation at the ends dropped, spaces collapsed.
public func normalizedQuote(_ s: String) -> String {
    let trimmed = s.lowercased()
        .replacing(/\s+/, with: " ")
        .trimmingCharacters(in: CharacterSet(charactersIn: " “”\"'‘’«».…,;:").union(.whitespacesAndNewlines))
    return trimmed
}

/// Merges books with the same title and drops repeated highlights inside each (Kindle keeps every edit).
func mergeBooks(_ books: [HighlightBook]) -> [HighlightBook] {
    var order: [String] = []
    var byId: [String: HighlightBook] = [:]
    for b in books {
        if var have = byId[b.id] {
            have.highlights += b.highlights
            if have.author.isEmpty { have.author = b.author }
            byId[b.id] = have
        } else {
            order.append(b.id); byId[b.id] = b
        }
    }
    return order.compactMap { id in
        guard var b = byId[id] else { return nil }
        var seen = Set<String>()
        b.highlights = b.highlights.filter { !$0.id.isEmpty && seen.insert($0.id).inserted }
        return b.highlights.isEmpty ? nil : b
    }
}

// MARK: Kindle: My Clippings.txt

public func parseMyClippings(_ text: String) -> [HighlightBook] {
    var books: [HighlightBook] = []
    let clean = text.replacingOccurrences(of: "\u{FEFF}", with: "").replacingOccurrences(of: "\r\n", with: "\n")
    for entry in clean.components(separatedBy: "==========") {
        let lines = entry.split(separator: "\n", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
        let content = lines.drop { $0.isEmpty }
        guard content.count >= 2 else { continue }
        let head = content[content.startIndex], meta = content[content.startIndex + 1]
        let body = content.dropFirst(2).joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { continue }
        let (title, author) = splitTitleAuthor(head)
        let lower = meta.lowercased()
        let page = firstMatch(meta, /(?i)page\s+([0-9ivxlcdm]+)/) ?? ""
        let location = firstMatch(meta, /(?i)location\s+([0-9]+(?:-[0-9]+)?)/) ?? ""
        if lower.contains("bookmark") { continue }
        if lower.contains("your note") {
            // A note belongs to the last highlight of the book on the same page or location.
            if let bi = books.lastIndex(where: { $0.title == title }),
               let hi = books[bi].highlights.lastIndex(where: { (!page.isEmpty && $0.page == page) || location.isEmpty || $0.page.isEmpty }) {
                books[bi].highlights[hi].note = body
            }
            continue
        }
        books.append(HighlightBook(title: title, author: author, origin: "Kindle", highlights: [Highlight(text: body, page: page)]))
    }
    return mergeBooks(books)
}

/// "Range: Why Generalists Triumph (David Epstein)" → title and author.
func splitTitleAuthor(_ head: String) -> (String, String) {
    let h = head.trimmingCharacters(in: .whitespaces)
    guard h.hasSuffix(")"), let open = h.range(of: "(", options: .backwards) else { return (h, "") }
    let author = String(h[open.upperBound..<h.index(before: h.endIndex)]).trimmingCharacters(in: .whitespaces)
    let title = String(h[..<open.lowerBound]).trimmingCharacters(in: .whitespaces)
    return title.isEmpty ? (h, "") : (title, author)
}

private func firstMatch(_ s: String, _ re: Regex<(Substring, Substring)>) -> String? {
    s.firstMatch(of: re).map { String($0.output.1) }
}

// MARK: Kindle: the exported notebook (HTML)

public func parseKindleNotebook(_ html: String) -> [HighlightBook] {
    let title = decodeEntities(firstDiv(html, "bookTitle") ?? "")
    let author = decodeEntities(firstDiv(html, "authors") ?? "")
    guard !title.isEmpty else { return [] }
    // Headings and texts alternate. Kindle sometimes closes noteText with </h3>.
    let re = /(?is)<(?:div|h3)[^>]*class\s*=\s*['"](noteHeading|noteText)['"][^>]*>(.*?)<\/(?:div|h3)>/
    var highlights: [Highlight] = []
    var pending: (isNote: Bool, page: String)?
    for m in html.matches(of: re) {
        let kind = String(m.output.1), inner = decodeEntities(stripTags(String(m.output.2)))
        if kind == "noteHeading" {
            let page = firstMatch(inner, /(?i)page\s+([0-9ivxlcdm]+)/) ?? ""
            pending = (inner.lowercased().hasPrefix("note"), page)
        } else if let p = pending {
            if p.isNote {
                if let i = highlights.lastIndex(where: { $0.page == p.page || p.page.isEmpty }) { highlights[i].note = inner }
            } else {
                highlights.append(Highlight(text: inner, page: p.page))
            }
            pending = nil
        }
    }
    return mergeBooks([HighlightBook(title: title, author: author, origin: "Kindle", highlights: highlights)])
}

private func firstDiv(_ html: String, _ cls: String) -> String? {
    guard let m = html.firstMatch(of: try! Regex<(Substring, Substring)>("(?is)<div[^>]*class\\s*=\\s*['\"]\(cls)['\"][^>]*>(.*?)</div>")) else { return nil }
    return stripTags(String(m.output.1))
}

private func stripTags(_ s: String) -> String {
    s.replacing(/<[^>]+>/, with: "").replacing(/\s+/, with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
}

func decodeEntities(_ s: String) -> String {
    var out = s
    for (k, v) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&#39;", "'"), ("&apos;", "'"), ("&nbsp;", " ")] {
        out = out.replacingOccurrences(of: k, with: v)
    }
    out = out.replacing(/&#(x?)([0-9a-fA-F]+);/) { m in
        let value = UInt32(String(m.output.2), radix: m.output.1.isEmpty ? 10 : 16)
        return value.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? String(m.output.0)
    }
    return out.replacingOccurrences(of: "&amp;", with: "&")
}

// MARK: Readwise: the export API's JSON

/// One page of `GET https://readwise.io/api/v2/export/`. Returns the books and the next page's cursor.
public func parseReadwiseExport(_ data: Data) throws -> (books: [HighlightBook], next: String?) {
    struct Page: Decodable {
        struct Book: Decodable {
            let title: String?
            let readable_title: String?
            let author: String?
            let highlights: [H]
        }
        struct H: Decodable {
            let text: String
            let note: String?
            let location: Int?
            let location_type: String?
            let is_deleted: Bool?
        }
        let results: [Book]
        let nextPageCursor: String?
    }
    let page = try JSONDecoder().decode(Page.self, from: data)
    let books = page.results.map { b in
        HighlightBook(title: b.readable_title ?? b.title ?? "", author: b.author ?? "", origin: "Readwise",
                      highlights: b.highlights.filter { $0.is_deleted != true }.map { h in
                          Highlight(text: h.text, page: h.location_type == "page" ? h.location.map(String.init) ?? "" : "",
                                    note: h.note ?? "")
                      })
    }
    let cursor = page.nextPageCursor.map { "\($0)" }
    return (mergeBooks(books.filter { !$0.title.isEmpty }), cursor)
}

// MARK: Into the box

extension Box {
    /// Every quote already in the box: slips, literature notes (one line each) and notes.
    public var knownQuotes: Set<String> {
        var out = Set<String>()
        for f in fleeting { out.insert(normalizedQuote(stripPageSuffix(f.text))) }
        for l in lit {
            out.insert(normalizedQuote(l.text))
            for line in l.text.split(separator: "\n") { out.insert(normalizedQuote(stripPageSuffix(String(line)))) }
        }
        return out
    }

    /// True when the highlight is already somewhere in the box, as a slip, in a literature note or in a note's text.
    public func hasHighlight(_ h: Highlight, known: Set<String>? = nil) -> Bool {
        let q = h.id
        if (known ?? knownQuotes).contains(q) { return true }
        return q.count >= 24 && notes.contains { normalizedQuote($0.body).contains(q) }
    }

    /// Sends the picked highlights to the inbox, one slip each, and adds them to the book's literature note
    /// (made, with its source, the first time). Highlights already in the box are skipped. Returns how many went.
    @discardableResult
    public mutating func importHighlights(_ book: HighlightBook, picked: [Highlight], now: Millis) -> Int {
        let known = knownQuotes
        var seen = Set<String>()
        let fresh = picked.filter { !hasHighlight($0, known: known) && seen.insert($0.id).inserted }
        guard !fresh.isEmpty else { return 0 }

        let src: String
        if let s = sources.first(where: { $0.title.lowercased() == book.title.lowercased() }) {
            src = s.id
        } else {
            var sid = "s\(now)"
            var bump: Millis = 1
            while sources.contains(where: { $0.id == sid }) { sid = "s\(now + bump)"; bump += 1 }
            sources.append(Source(id: sid, author: book.author, year: "", title: book.title, kind: book.origin == "PDF" ? "Paper" : "Book"))
            src = sid
        }

        let lines = fresh.map { quoteLine($0) }
        if let i = lit.firstIndex(where: { $0.src == src && isHighlightsNote($0) }) {
            lit[i].text += "\n" + lines.joined(separator: "\n")
        } else {
            lit.append(LitNote(id: nextLitId(lit), src: src, text: lines.joined(separator: "\n"), page: ""))
        }
        // Oldest first into the inbox, so the book's first highlight ends up on top.
        for (k, h) in fresh.enumerated().reversed() {
            var text = quoteLine(h)
            if !jsTrim(h.note).isEmpty { text += "\nYour note: " + jsTrim(h.note) }
            capture(text, originLabel: "\(book.origin) · \(trunc(book.title, 40))", now: now + Millis(fresh.count - 1 - k))
        }
        return fresh.count
    }
}

/// “Quote” (p. 112)
public func quoteLine(_ h: Highlight) -> String {
    let q = "“" + jsTrim(h.text).trimmingCharacters(in: CharacterSet(charactersIn: "“”\"")) + "”"
    return h.page.isEmpty ? q : q + " (p. \(h.page))"
}

private func stripPageSuffix(_ s: String) -> String {
    s.split(separator: "\n").first.map(String.init)?.replacing(/\s*\(p\.\s*[^)]*\)\s*$/, with: "") ?? s
}

/// A literature note made by an import: every line a quote.
func isHighlightsNote(_ l: LitNote) -> Bool {
    l.page.isEmpty && l.text.split(separator: "\n").allSatisfy { $0.hasPrefix("“") }
}
