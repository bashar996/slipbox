// Formatting (build list item 6): the Markdown a note's body may carry, read one line at a time.
// Inline: **bold**, *italic* or _italic_, ~~strike~~, ==highlight==, `code`, [[id]]. They nest and combine
// on one line ("**bold _italic_ inside**", "***both***"). Lines: "# heading", "> quote", "- item", "- [ ] task".
// Offsets are UTF-16 code units within the line, like JavaScript, so the Mac can follow the same rules.

import Foundation

/// The inline styles a stretch of text has. They combine.
public struct InlineStyle: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let bold = InlineStyle(rawValue: 1)
    public static let italic = InlineStyle(rawValue: 2)
    public static let strike = InlineStyle(rawValue: 4)
    public static let mark = InlineStyle(rawValue: 8)
    public static let code = InlineStyle(rawValue: 16)
    public static let link = InlineStyle(rawValue: 32)
}

/// What a whole line is.
public enum LineStyle: Equatable, Sendable {
    case plain
    /// "# ", "## " or "### ".
    case heading(Int)
    case quote
    case bullet
    case task(done: Bool)
}

/// A stretch of a line: text with its styles, or a marker ("**", "[[") that only shapes the text around it.
public struct FormatRun: Equatable, Sendable {
    public var start: Int
    public var end: Int
    public var style: InlineStyle
    public var isMarker: Bool
    /// For the ID inside `[[id]]`, cleaned with toId.
    public var linkId: String?

    public init(start: Int, end: Int, style: InlineStyle, isMarker: Bool = false, linkId: String? = nil) {
        self.start = start; self.end = end; self.style = style; self.isMarker = isMarker; self.linkId = linkId
    }
}

public struct FormattedLine: Equatable, Sendable {
    public var style: LineStyle
    /// How long the line's own marker is ("# ", "> ", "- [ ] "), from the start of the line.
    public var prefix: Int
    /// From `prefix` to the end of the line, in order, with no gaps.
    public var runs: [FormatRun]
}

/// Reads one line (no line breaks in it).
public func formatLine(_ line: String) -> FormattedLine {
    let u = Array(line.utf16)
    let (style, prefix) = lineStyle(u)
    var parser = InlineParser(u: u)
    parser.parse(prefix, u.count, [])
    return FormattedLine(style: style, prefix: prefix, runs: parser.runs)
}

/// The text of a line without its markers, and the styles of each stretch: for previews and the reading view.
public func formattedText(_ line: FormattedLine, in text: String) -> [(text: String, style: InlineStyle, linkId: String?)] {
    let u = Array(text.utf16)
    return line.runs.filter { !$0.isMarker && $0.end > $0.start }.map {
        (String(decoding: u[$0.start..<$0.end], as: UTF16.self), $0.style, $0.linkId)
    }
}

private enum C {
    static let star: UInt16 = 0x2A, under: UInt16 = 0x5F, tilde: UInt16 = 0x7E, equals: UInt16 = 0x3D
    static let tick: UInt16 = 0x60, open: UInt16 = 0x5B, close: UInt16 = 0x5D, hash: UInt16 = 0x23
    static let gt: UInt16 = 0x3E, dash: UInt16 = 0x2D, space: UInt16 = 0x20, x: UInt16 = 0x78, X: UInt16 = 0x58
}

private func isSpace(_ c: UInt16) -> Bool { c == 0x20 || c == 0x09 || c == 0xA0 || c == 0x0A || c == 0x0D }

private func isWordChar(_ c: UInt16) -> Bool {
    guard let s = Unicode.Scalar(c) else { return false }
    return CharacterSet.alphanumerics.contains(s)
}

private func lineStyle(_ u: [UInt16]) -> (LineStyle, Int) {
    func at(_ i: Int) -> UInt16? { i < u.count ? u[i] : nil }
    // Headings: one to three "#", then a space.
    var hashes = 0
    while at(hashes) == C.hash { hashes += 1 }
    if (1...3).contains(hashes), at(hashes) == C.space { return (.heading(hashes), hashes + 1) }
    if at(0) == C.gt { return (.quote, at(1) == C.space ? 2 : 1) }
    if (at(0) == C.dash || at(0) == C.star), at(1) == C.space {
        if at(2) == C.open, at(4) == C.close, at(5) == C.space || at(5) == nil, let m = at(3) {
            if m == C.space { return (.task(done: false), min(6, u.count)) }
            if m == C.x || m == C.X { return (.task(done: true), min(6, u.count)) }
        }
        return (.bullet, 2)
    }
    return (.plain, 0)
}

private struct InlineParser {
    let u: [UInt16]
    var runs: [FormatRun] = []

    private struct Delimiter { let chars: [UInt16]; let style: InlineStyle; var single: Bool { chars.count == 1 } }
    private static let delimiters: [Delimiter] = [
        Delimiter(chars: [C.star, C.star], style: .bold),
        Delimiter(chars: [C.tilde, C.tilde], style: .strike),
        Delimiter(chars: [C.equals, C.equals], style: .mark),
        Delimiter(chars: [C.star], style: .italic),
        Delimiter(chars: [C.under], style: .italic),
    ]

    private func matches(_ d: Delimiter, at i: Int, _ hi: Int) -> Bool {
        guard i + d.chars.count <= hi else { return false }
        for (k, c) in d.chars.enumerated() where u[i + k] != c { return false }
        return true
    }

    private mutating func add(_ start: Int, _ end: Int, _ style: InlineStyle, marker: Bool = false, link: String? = nil) {
        guard end > start else { return }
        runs.append(FormatRun(start: start, end: end, style: style, isMarker: marker, linkId: link))
    }

    /// Where `d` closes after `from`, or nil. The closer follows a non-space; a run of the same
    /// character closes at its end, so "***both***" reads as bold around "*both*".
    private func closer(_ d: Delimiter, from: Int, hi: Int) -> Int? {
        var j = from + 1
        while j + d.chars.count <= hi {
            if u[j] == C.tick, let end = (j + 1..<hi).first(where: { u[$0] == C.tick }) { j = end + 1; continue }
            if matches(d, at: j, hi), !isSpace(u[j - 1]) {
                if d.single {
                    let c = d.chars[0]
                    let lone = u[j - 1] != c && (j + 1 >= hi || u[j + 1] != c)
                    let wordEnd = c != C.under || j + 1 >= hi || !isWordChar(u[j + 1])
                    if lone && wordEnd { return j }
                } else {
                    var k = j
                    while k + d.chars.count < hi, u[k + d.chars.count] == d.chars[0] { k += 1 }
                    return k
                }
            }
            j += 1
        }
        return nil
    }

    mutating func parse(_ lo: Int, _ hi: Int, _ style: InlineStyle) {
        var i = lo, textStart = lo
        func flushText(_ parser: inout InlineParser, to j: Int) { parser.add(textStart, j, style) }
        outer: while i < hi {
            // `code`: nothing inside is read.
            if u[i] == C.tick, let j = (i + 1..<hi).first(where: { u[$0] == C.tick }), j > i + 1 {
                flushText(&self, to: i)
                add(i, i + 1, style.union(.code), marker: true)
                add(i + 1, j, style.union(.code))
                add(j, j + 1, style.union(.code), marker: true)
                i = j + 1; textStart = i
                continue
            }
            // [[id]]
            if u[i] == C.open, i + 1 < hi, u[i + 1] == C.open,
               let j = (i + 2..<hi).first(where: { u[$0] == C.close || u[$0] == C.open }), u[j] == C.close,
               j + 1 < hi, u[j + 1] == C.close, j > i + 2 {
                let raw = String(decoding: u[(i + 2)..<j], as: UTF16.self)
                let id = toId(raw)
                if !id.isEmpty, inlineLinkIds("[[\(raw)]]").first == id {
                    flushText(&self, to: i)
                    add(i, i + 2, style.union(.link), marker: true)
                    add(i + 2, j, style.union(.link), link: id)
                    add(j, j + 2, style.union(.link), marker: true)
                    i = j + 2; textStart = i
                    continue
                }
            }
            for d in Self.delimiters where !style.contains(d.style) && matches(d, at: i, hi) {
                let after = i + d.chars.count
                guard after < hi, !isSpace(u[after]) else { continue }
                if d.single {
                    let c = d.chars[0]
                    if u[after] == c || (i > lo && u[i - 1] == c) { continue }
                    if c == C.under, i > 0, isWordChar(u[i - 1]) { continue }
                }
                guard let j = closer(d, from: after - 1, hi: hi), j > after else { continue }
                flushText(&self, to: i)
                add(i, after, style.union(d.style), marker: true)
                parse(after, j, style.union(d.style))
                add(j, j + d.chars.count, style.union(d.style), marker: true)
                i = j + d.chars.count; textStart = i
                continue outer
            }
            i += 1
        }
        flushText(&self, to: hi)
    }
}

// MARK: Commands

/// What a formatting button does.
public enum FormatCommand: String, CaseIterable, Sendable {
    case bold, italic, highlight, strike, code, heading, bullet, task, quote, link

    /// The marker typed around a selection, for inline styles.
    public var marker: String? {
        switch self {
        case .bold: "**"
        case .italic: "_"
        case .highlight: "=="
        case .strike: "~~"
        case .code: "`"
        default: nil
        }
    }

    /// The marker at the start of each line, for line styles.
    public var linePrefix: String? {
        switch self {
        case .heading: "# "
        case .bullet: "- "
        case .task: "- [ ] "
        case .quote: "> "
        default: nil
        }
    }
}

/// The result of a command: new text, and the selection to show (UTF-16).
public struct FormatEdit: Equatable, Sendable {
    public var text: String
    public var selection: Range<Int>
}

/// Applies a command to `selection` (UTF-16 offsets). Inline styles wrap the selection, or unwrap it when it's
/// already wrapped; with nothing selected they insert a pair with the caret between. Line styles toggle the
/// marker on every line the selection touches. Link inserts "[[" (the suggestions take it from there).
public func applyFormat(_ command: FormatCommand, to text: String, selection: Range<Int>) -> FormatEdit {
    let u = Array(text.utf16)
    let lo = max(0, min(selection.lowerBound, u.count)), hi = max(lo, min(selection.upperBound, u.count))
    func str(_ a: ArraySlice<UInt16>) -> String { String(decoding: a, as: UTF16.self) }

    if command == .link {
        let out = str(u[..<lo]) + "[[" + str(u[hi...])
        return FormatEdit(text: out, selection: (lo + 2)..<(lo + 2))
    }
    if let marker = command.marker {
        let m = Array(marker.utf16), n = m.count
        // Keep trailing spaces outside, as a double-tap often selects "word ".
        var end = hi
        while end > lo, isSpace(u[end - 1]) { end -= 1 }
        let wrappedOutside = lo >= n && end + n <= u.count && Array(u[(lo - n)..<lo]) == m && Array(u[end..<(end + n)]) == m
        if wrappedOutside {
            let out = str(u[..<(lo - n)]) + str(u[lo..<end]) + str(u[(end + n)...])
            return FormatEdit(text: out, selection: (lo - n)..<(end - n))
        }
        let inner = Array(u[lo..<end])
        if inner.count >= 2 * n, Array(inner.prefix(n)) == m, Array(inner.suffix(n)) == m {
            let out = str(u[..<lo]) + str(u[(lo + n)..<(end - n)]) + str(u[end...])
            return FormatEdit(text: out, selection: lo..<(end - 2 * n))
        }
        let out = str(u[..<lo]) + marker + str(u[lo..<end]) + marker + str(u[end...])
        return FormatEdit(text: out, selection: (lo + n)..<(end + n))
    }
    guard let prefix = command.linePrefix else { return FormatEdit(text: text, selection: lo..<hi) }
    // Every line the selection touches.
    var starts: [Int] = []
    var s = lo
    while s > 0, u[s - 1] != 0x0A { s -= 1 }
    starts.append(s)
    var k = s
    while k < hi { if u[k] == 0x0A, k + 1 <= hi { starts.append(k + 1) }; k += 1 }
    let lines = starts.map { start -> (Int, Int, LineStyle) in
        var e = start
        while e < u.count, u[e] != 0x0A { e += 1 }
        let (style, len) = lineStyle(Array(u[start..<e]))
        return (start, len, style)
    }
    let target = formatLine(prefix + "x").style
    let removing = lines.allSatisfy { $0.2 == target || (target == .task(done: false) && $0.2 == .task(done: true)) }
    var out = u
    let added = removing ? 0 : prefix.utf16.count
    var total = 0
    for (start, len, _) in lines.reversed() {
        out.replaceSubrange(start..<(start + len), with: removing ? [] : Array(prefix.utf16))
        total += added - len
    }
    let (firstStart, firstLen, _) = lines[0]
    let newLo = lo >= firstStart + firstLen ? lo + added - firstLen : firstStart + added
    let newHi = max(newLo, hi + total)
    return FormatEdit(text: str(out[...]), selection: newLo..<newHi)
}

/// The inline styles at a caret (UTF-16 offset in `text`): for showing which buttons are on.
public func inlineStyle(at caret: Int, in text: String) -> InlineStyle {
    let u = Array(text.utf16)
    let c = max(0, min(caret, u.count))
    var s = c
    while s > 0, u[s - 1] != 0x0A { s -= 1 }
    var e = c
    while e < u.count, u[e] != 0x0A { e += 1 }
    let line = formatLine(String(decoding: u[s..<e], as: UTF16.self))
    let at = c - s
    // The run the caret sits in or just after.
    let run = line.runs.first { !$0.isMarker && $0.start < at && at <= $0.end }
        ?? line.runs.first { !$0.isMarker && $0.start == at }
    return run?.style ?? []
}
