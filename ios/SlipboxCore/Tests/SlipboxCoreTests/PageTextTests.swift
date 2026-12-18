import Testing
@testable import SlipboxCore

@Suite("Photo of a page")
struct PageTextTests {
    let page = [
        "162 · THE DIFFERENCE",
        "convergent thinking narrows the field to",
        "one answer, which is why teams that",
        "start converging too early lose the very",
        "options that diverse members bring. The",
        "first confident framing in the room tends",
        "to become everyone's framing, and a",
    ]

    @Test func findsThePageInTheRunningHeadOrFoot() {
        #expect(guessPageNumber(lines: page) == "162")
        #expect(guessPageNumber(lines: ["Chapter 7", "Some text here", "more text", "THE DIFFERENCE · 163"]) == "163")
        #expect(guessPageNumber(lines: ["text", "more", "  41 "]) == "41")
        #expect(guessPageNumber(lines: ["The Difference 88", "body text", "more body", "end"]) == "88")
        #expect(guessPageNumber(lines: ["١٢٣", "نص"]) == "123")
        #expect(guessPageNumber(lines: ["In 1999 we found", "that teams", "do things", "the end of it"]) == nil)
    }

    @Test func makesAQuoteFromLines() {
        #expect(quoteFromLines(Array(page[5...6])) == "“…first confident framing in the room tends to become everyone's framing, and a…”")
        #expect(quoteFromLines(["The diver-", "gence ends.  "]) == "“The divergence ends.”")
        #expect(quoteFromLines(["Well-", "Known things."]) == "“Well- Known things.”")
        #expect(quoteFromLines(["“Already quoted.”"]) == "“Already quoted.”")
        #expect(quoteFromLines(["", "  "]) == "")
    }

    @Test func marksLinesLeftOutBetweenRuns() {
        #expect(quoteFromRuns([[page[5]], [page[2], page[3]]])
                == "“…first confident framing in the room tends … one answer, which is why teams that start converging too early lose the very…”")
        #expect(quoteFromRuns([["It ends."], ["It starts."]]) == "“It ends. … It starts.”")
        #expect(quoteFromRuns([["One run."]]) == "“One run.”")
        #expect(quoteFromRuns([]) == "")
    }
}
