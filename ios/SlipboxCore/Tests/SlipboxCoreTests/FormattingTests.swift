// Formatting (build list item 6): reading Markdown one line at a time, and the formatting commands.

import Testing
@testable import SlipboxCore

@Suite("Formatting")
struct FormattingTests {
    /// The visible text with its styles, markers dropped.
    private func seen(_ line: String) -> [String] {
        let f = formatLine(line)
        return formattedText(f, in: line).map { t, s, _ in
            var tags: [String] = []
            if s.contains(.bold) { tags.append("b") }
            if s.contains(.italic) { tags.append("i") }
            if s.contains(.strike) { tags.append("s") }
            if s.contains(.mark) { tags.append("m") }
            if s.contains(.code) { tags.append("c") }
            if s.contains(.link) { tags.append("l") }
            return tags.isEmpty ? t : "\(tags.joined()):\(t)"
        }
    }

    @Test func stylesNestAndCombine() {
        #expect(seen("**bold _italic_ inside**") == ["b:bold ", "bi:italic", "b: inside"])
        #expect(seen("==mark with `code`==") == ["m:mark with ", "mc:code"])
        #expect(seen("**see [[1a2]]**") == ["b:see ", "bl:1a2"])
        #expect(seen("~~*old* idea~~") == ["is:old", "s: idea"])
        #expect(seen("***both*** and `x`") == ["bi:both", " and ", "c:x"])
    }

    @Test func lineStyles() {
        let q = formatLine("> **Page:** _quote_")
        #expect(q.style == .quote && q.prefix == 2)
        #expect(seen("> **Page:** _quote_") == ["b:Page:", " ", "i:quote"])
        #expect(formatLine("- [ ] check ==this==").style == .task(done: false))
        #expect(formatLine("- [x] done").style == .task(done: true))
        #expect(formatLine("- item").style == .bullet)
        #expect(formatLine("## Two").style == .heading(2))
        #expect(formatLine("#hashtag").style == .plain)
        #expect(formatLine("-5 degrees").style == .plain)
    }

    @Test func plainTextIsLeftAlone() {
        #expect(seen("2 * 3 * 4 and snake_case_name") == ["2 * 3 * 4 and snake_case_name"])
        #expect(seen("an **unclosed bold") == ["an **unclosed bold"])
        #expect(seen("** not bold **") == ["** not bold **"])
        #expect(seen("[[not an id!]]") == ["[[not an id!]]"])
        #expect(seen("") == [])
    }

    @Test func runsCoverTheLineInUTF16() {
        let line = "يقول **مهم** 😀 _جدا_"
        let f = formatLine(line)
        #expect(f.runs.first?.start == 0)
        #expect(f.runs.last?.end == line.utf16.count)
        for (a, b) in zip(f.runs, f.runs.dropFirst()) { #expect(a.end == b.start) }
        #expect(seen(line) == ["يقول ", "b:مهم", " 😀 ", "i:جدا"])
    }

    @Test func inlineCommandsWrapAndUnwrap() {
        let t = "one two three"
        let wrapped = applyFormat(.bold, to: t, selection: 4..<8)   // "two " keeps its space outside
        #expect(wrapped == FormatEdit(text: "one **two** three", selection: 6..<9))
        #expect(applyFormat(.bold, to: wrapped.text, selection: wrapped.selection) == FormatEdit(text: t, selection: 4..<7))
        #expect(applyFormat(.bold, to: "one **two** three", selection: 4..<11).text == t)
        #expect(applyFormat(.highlight, to: "ab", selection: 1..<1) == FormatEdit(text: "a====b", selection: 3..<3))
        #expect(applyFormat(.link, to: "see ", selection: 4..<4) == FormatEdit(text: "see [[", selection: 6..<6))
    }

    @Test func lineCommandsToggleEveryLineTouched() {
        let t = "first\nsecond\nthird"
        let listed = applyFormat(.bullet, to: t, selection: 2..<9)
        #expect(listed.text == "- first\n- second\nthird")
        #expect(listed.selection == 4..<13)
        #expect(applyFormat(.bullet, to: listed.text, selection: listed.selection).text == t)
        #expect(applyFormat(.quote, to: "- first", selection: 3..<3).text == "> first")
        #expect(applyFormat(.heading, to: "x", selection: 0..<0) == FormatEdit(text: "# x", selection: 2..<2))
    }

    @Test func styleAtTheCaret() {
        let t = "a **bold _both_** z"
        #expect(inlineStyle(at: 6, in: t) == .bold)
        #expect(inlineStyle(at: 12, in: t) == [.bold, .italic])
        #expect(inlineStyle(at: 1, in: t) == [])
    }
}
