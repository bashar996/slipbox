// Text matching (handover section 5, "Text matching"): digits, fold, toId, inline links.
// Reference: digits, fold, toId, LINK_RE, plain and trunc in logic/slipbox-core.js.
// Lengths and offsets follow JavaScript (UTF-16 code units) so limits and snippets match the web app.

import Foundation

/// Arabic-Indic (U+0660–0669) and Persian (U+06F0–06F9) digits to Latin digits.
public func digits(_ s: String) -> String {
    var out = String.UnicodeScalarView()
    for u in s.unicodeScalars {
        switch u.value {
        case 0x0660...0x0669: out.append(Unicode.Scalar(u.value - 0x0660 + 0x30)!)
        case 0x06F0...0x06F9: out.append(Unicode.Scalar(u.value - 0x06F0 + 0x30)!)
        default: out.append(u)
        }
    }
    return String(out)
}

/// The form used for every search and duplicate check: digits, NFC, lowercase, then Arabic
/// diacritics and tatweel stripped and letter variants unified (alef forms, alef maqsura, ta marbuta, hamza carriers).
public func fold(_ s: String) -> String {
    let base = digits(s).precomposedStringWithCanonicalMapping.lowercased()
    var out = String.UnicodeScalarView()
    for u in base.unicodeScalars {
        switch u.value {
        case 0x064B...0x065F, 0x0670, 0x06D6...0x06ED, 0x0640: continue          // diacritics, Quranic marks, tatweel
        case 0x0622, 0x0623, 0x0625, 0x0671: out.append("\u{0627}")               // alef forms → bare alef
        case 0x0649: out.append("\u{064A}")                                       // alef maqsura → ya
        case 0x0629: out.append("\u{0647}")                                       // ta marbuta → ha
        case 0x0624: out.append("\u{0648}")                                       // hamza on waw → waw
        case 0x0626: out.append("\u{064A}")                                       // hamza on ya → ya
        default: out.append(u)
        }
    }
    return String(out)
}

/// Cleans a typed ID: digits, lowercase, no whitespace.
public func toId(_ s: String) -> String {
    String(digits(s).lowercased().unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) }.map(Character.init))
}

/// JavaScript's `String.prototype.trim()` whitespace set.
public func jsTrim(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }

/// JavaScript's `.length`: UTF-16 code units.
public func jsLength(_ s: String) -> Int { s.utf16.count }

// MARK: Inline links

/// One piece of a paragraph: plain text, or an inline `[[id]]` link (ID already cleaned with toId).
public enum InlineSegment: Equatable, Sendable {
    case text(String)
    case link(id: String)
}

private let linkInner = "[0-9a-z\\u0660-\\u0669\\u06F0-\\u06F9]+"
private let linkRegex = try! NSRegularExpression(pattern: "\\[\\[\\s*(\(linkInner))\\s*\\]\\]")

/// Every `[[id]]` in a body, cleaned with toId, in order (LINK_RE).
public func inlineLinkIds(_ body: String) -> [String] {
    let ns = body as NSString
    return linkRegex.matches(in: body, range: NSRange(location: 0, length: ns.length)).map { toId(ns.substring(with: $0.range(at: 1))) }
}

/// A paragraph split into text and inline links, as the reading view renders it.
public func inlineSegments(_ paragraph: String) -> [InlineSegment] {
    let ns = paragraph as NSString
    var out: [InlineSegment] = []
    var cursor = 0
    for m in linkRegex.matches(in: paragraph, range: NSRange(location: 0, length: ns.length)) {
        if m.range.location > cursor { out.append(.text(ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor)))) }
        out.append(.link(id: toId(ns.substring(with: m.range(at: 1)))))
        cursor = m.range.location + m.range.length
    }
    if cursor < ns.length { out.append(.text(ns.substring(from: cursor))) }
    return out
}

/// Inline links rewritten as `(2a)`, for Markdown and plain previews.
public func plain(_ body: String) -> String {
    let ns = body as NSString
    var out = ""
    var cursor = 0
    for m in linkRegex.matches(in: body, range: NSRange(location: 0, length: ns.length)) {
        out += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
        out += "(" + toId(ns.substring(with: m.range(at: 1))) + ")"
        cursor = m.range.location + m.range.length
    }
    return out + ns.substring(from: cursor)
}

/// Paragraphs: split on blank lines, empty ones dropped (`split(/\n\s*\n/)`).
public func paragraphs(_ body: String) -> [String] {
    let re = try! NSRegularExpression(pattern: "\\n\\s*\\n")
    let ns = body as NSString
    var parts: [String] = []
    var cursor = 0
    for m in re.matches(in: body, range: NSRange(location: 0, length: ns.length)) {
        parts.append(ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor)))
        cursor = m.range.location + m.range.length
    }
    parts.append(ns.substring(from: cursor))
    return parts.filter { !jsTrim($0).isEmpty }
}

/// Shortens a title for lists: trims, "Untitled" when empty, an ellipsis past `n` characters.
public func trunc(_ t: String, _ n: Int = 42) -> String {
    let s = jsTrim(t).isEmpty ? "Untitled" : jsTrim(t)
    let ns = s as NSString
    guard ns.length > n else { return s }
    var cut = ns.substring(to: n - 1)
    while let last = cut.unicodeScalars.last, CharacterSet.whitespacesAndNewlines.contains(last) { cut.unicodeScalars.removeLast() }
    return cut + "…"
}

/// UTF-16 based `indexOf`, like JavaScript. Returns -1 when absent.
func jsIndexOf(_ haystack: String, _ needle: String) -> Int {
    let r = (haystack as NSString).range(of: needle, options: .literal)
    return r.location == NSNotFound ? -1 : r.location
}

/// UTF-16 based `slice(from, to)`, clamped like JavaScript.
func jsSlice(_ s: String, _ from: Int, _ to: Int) -> String {
    let ns = s as NSString
    let a = max(0, min(from, ns.length)), b = max(a, min(to, ns.length))
    return ns.substring(with: NSRange(location: a, length: b - a))
}

// MARK: Typing [[ (build list item 5)

/// An inline link being typed: "[[" then the query, ending at the caret. Offsets are UTF-16 code units,
/// like JavaScript, so the Mac can use the same numbers.
public struct OpenInlineLink: Equatable, Sendable {
    /// Where "[[" starts.
    public var start: Int
    /// The caret: the end of the query.
    public var end: Int
    /// What's typed after "[[", trimmed.
    public var query: String
}

/// The "[[" the caret is in, if any: "[[" followed by up to 40 characters with no "[", "]" or line break.
public func openInlineLink(in text: String, caret: Int) -> OpenInlineLink? {
    let u = Array(text.utf16)
    guard caret >= 2, caret <= u.count else { return nil }
    var i = caret
    while i >= 2 {
        let c = u[i - 1]
        if c == 0x5B, u[i - 2] == 0x5B {                                   // "[["
            let start = i - 2
            guard caret - i <= 40 else { return nil }
            let query = String(decoding: u[i..<caret], as: UTF16.self)
            return OpenInlineLink(start: start, end: caret, query: jsTrim(query))
        }
        if c == 0x5B || c == 0x5D || c == 0x0A || c == 0x0D { return nil }    // "[", "]", line break
        i -= 1
    }
    return nil
}

/// Replaces the open "[[query" (and a "]]" right after the caret, if the editor closed it) with "[[id]]".
/// Returns the new text and the caret after the link.
public func completeInlineLink(in text: String, _ open: OpenInlineLink, id: String) -> (text: String, caret: Int) {
    let u = Array(text.utf16)
    var end = min(open.end, u.count)
    if end + 1 < u.count, u[end] == 0x5D, u[end + 1] == 0x5D { end += 2 }
    let link = Array("[[\(id)]]".utf16)
    let out = Array(u[..<open.start]) + link + Array(u[end...])
    return (String(decoding: out, as: UTF16.self), open.start + link.count)
}

/// The notes to offer for "[[query": search's ranking (exact ID, ID prefix, title, body), or the most
/// recently opened notes when nothing is typed yet. Never the note being edited.
public func inlineLinkSuggestions(_ query: String, in box: Box, excluding: String, limit: Int = 6) -> [String] {
    let r = search(query, in: box)
    let ids = jsTrim(query).isEmpty
        ? box.liveNotes.enumerated().sorted { ($0.element.visited, -$0.offset) > ($1.element.visited, -$1.offset) }.map(\.element.id)
        : r.notes.map(\.id)
    return Array(ids.filter { $0 != excluding }.prefix(limit))
}
