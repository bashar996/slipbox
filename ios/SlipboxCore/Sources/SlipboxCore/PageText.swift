import Foundation

// Build list item 10, photo of a page: what's read from the photo's lines (recognised on the device by
// the app) becomes a literature note with its page number.

/// The page number printed on a photographed page, from its running head or foot: a line that is only a
/// number ("163"), or starts or ends with one ("162 · THE DIFFERENCE", "The Difference 163"). The top two
/// lines are tried first, then the bottom two; a number on its own or beside a separator wins over one
/// after a word, and chapter headings ("Chapter 7") are skipped. Arabic-Indic digits count. Nil when
/// none looks like one.
public func guessPageNumber(lines: [String]) -> String? {
    let candidates = (Array(lines.prefix(2)) + Array(lines.suffix(2).reversed()))
        .map { asciiDigits($0).trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty && $0.range(of: #"^(chapter|part|section|book|الفصل|الباب|الجزء)\b"#, options: [.regularExpression, .caseInsensitive]) == nil }
    let strict = [#"^(\d{1,4})$"#, #"^(\d{1,4})\s*[·•|—–:]\s*\D"#, #"\D\s*[·•|—–:]\s*(\d{1,4})$"#]
    let loose = [#"^(\d{1,4})\s+\D"#, #"\D\s+(\d{1,4})$"#]
    for patterns in [strict, loose] {
        for text in candidates {
            if let n = firstNumber(text, patterns) { return n }
        }
    }
    return nil
}

private func firstNumber(_ text: String, _ patterns: [String]) -> String? {
    for pattern in patterns {
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text),
              let n = Int(text[r]), n > 0 else { continue }
        return String(n)
    }
    return nil
}

/// The quote made from several runs of neighbouring lines, with " … " where lines were left out between.
public func quoteFromRuns(_ runs: [[String]]) -> String {
    let parts = runs.map { quoteFromLines($0) }.filter { !$0.isEmpty }
    guard parts.count > 1 else { return parts.first ?? "" }
    // Drop each part's own marks and join; "…" at a seam is said once.
    let inner = parts.map { String($0.dropFirst().dropLast()) }
    var text = inner[0]
    for part in inner.dropFirst() {
        let left = text.hasSuffix("…") ? String(text.dropLast()) : text
        let right = part.hasPrefix("…") ? String(part.dropFirst()) : part
        text = left + " … " + right
    }
    return "“" + text + "”"
}

/// The quote made from the lines picked on the photo, in the page's order: broken words joined
/// ("conver-" + "gent"), spaces tidied, in quotation marks, with "…" where it starts or stops mid-sentence.
public func quoteFromLines(_ lines: [String]) -> String {
    var text = ""
    for raw in lines {
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { continue }
        if text.isEmpty {
            text = line
        } else if text.hasSuffix("-"), let first = line.first, first.isLetter, first.isLowercase {
            text.removeLast()
            text += line
        } else {
            text += " " + line
        }
    }
    text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    guard let first = text.first else { return "" }
    let quoteMarks: Set<Character> = ["\"", "“", "”", "«", "»"]
    if quoteMarks.contains(first) { text.removeFirst() }
    if let l = text.last, quoteMarks.contains(l) { text.removeLast() }
    let startsMid = text.first.map { $0.isLetter && $0.isLowercase } ?? false
    let endsMid = text.last.map { !".!?…؟".contains($0) } ?? false
    return "“" + (startsMid ? "…" : "") + text + (endsMid ? "…" : "") + "”"
}

private func asciiDigits(_ s: String) -> String {
    String(s.map { ch -> Character in
        if let v = ch.unicodeScalars.first?.value, (0x0660...0x0669).contains(v) || (0x06F0...0x06F9).contains(v) {
            return Character(String(v & 0xF))
        }
        return ch
    })
}
