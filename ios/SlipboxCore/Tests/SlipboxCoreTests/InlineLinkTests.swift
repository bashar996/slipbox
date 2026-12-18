// Typing [[ (build list item 5): finding the open link at the caret, completing it, and what to offer.

import Foundation
import Testing
@testable import SlipboxCore

@Suite("Typing [[")
struct InlineLinkTests {
    private func caretAtEnd(_ s: String) -> Int { s.utf16.count }

    @Test func findsTheOpenLinkAtTheCaret() {
        let t = "which is why [[diver"
        #expect(openInlineLink(in: t, caret: caretAtEnd(t)) == OpenInlineLink(start: 13, end: 20, query: "diver"))
        #expect(openInlineLink(in: "see [[", caret: 6)?.query == "")
        // Arabic and emoji count in UTF-16, like the Mac.
        let ar = "انظر 😀 [[تنو"
        #expect(openInlineLink(in: ar, caret: caretAtEnd(ar))?.query == "تنو")
    }

    @Test func noOpenLinkOnceClosedOrAcrossALine() {
        #expect(openInlineLink(in: "see [[2a]] then", caret: 15) == nil)
        #expect(openInlineLink(in: "see [[2a]]", caret: 10) == nil)
        #expect(openInlineLink(in: "[[2a\nmore", caret: 9) == nil)
        #expect(openInlineLink(in: "a [single", caret: 9) == nil)
        #expect(openInlineLink(in: "[[" + String(repeating: "x", count: 41), caret: 43) == nil)
        #expect(openInlineLink(in: "", caret: 0) == nil)
    }

    @Test func completesAndSwallowsAnAutoClosedBracket() {
        let t = "why [[div and more"
        let open = openInlineLink(in: t, caret: 9)!
        let done = completeInlineLink(in: t, open, id: "1a")
        #expect(done.text == "why [[1a]] and more")
        #expect(done.caret == 10)
        let closed = "why [[div]] more"
        let o2 = openInlineLink(in: closed, caret: 9)!
        #expect(completeInlineLink(in: closed, o2, id: "1a").text == "why [[1a]] more")
    }

    @Test func suggestionsRankLikeSearchAndSkipTheCurrentNote() {
        let box = Box.sample(now: 1_700_000_000_000)
        let ids = inlineLinkSuggestions("diver", in: box, excluding: "2a1")
        #expect(!ids.contains("2a1"))
        #expect(!ids.isEmpty && ids.count <= 6)
        #expect(inlineLinkSuggestions("1a", in: box, excluding: "2a1").first == "1a")
        #expect(inlineLinkSuggestions("", in: box, excluding: "2a1").count == 6)
    }
}
