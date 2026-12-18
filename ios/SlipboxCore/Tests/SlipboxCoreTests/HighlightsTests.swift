import Foundation
import Testing
@testable import SlipboxCore

@Suite("Highlights import")
struct HighlightsTests {
    let clippings = """
    \u{FEFF}Range: Why Generalists Triumph in a Specialized World (David Epstein)
    - Your Highlight on page 112 | Location 1700-1702 | Added on Monday, 2 December 2026 21:04:11

    Teams converge faster when everyone judges ideas against one shared rubric.
    ==========
    Range: Why Generalists Triumph in a Specialized World (David Epstein)
    - Your Note on page 112 | Location 1702 | Added on Monday, 2 December 2026 21:05:00

    use for 1a
    ==========
    Range: Why Generalists Triumph in a Specialized World (David Epstein)
    - Your Bookmark on page 120 | Location 1800 | Added on Monday, 2 December 2026 21:06:00


    ==========
    Thinking, Fast and Slow (Kahneman, Daniel)
    - Your Highlight at location 4200-4201 | Added on Tuesday, 3 December 2026 08:00:00

    Nothing in life is as important as you think it is while you are thinking about it.
    ==========
    Range: Why Generalists Triumph in a Specialized World (David Epstein)
    - Your Highlight on page 112 | Location 1700-1702 | Added on Monday, 2 December 2026 21:07:11

    Teams converge faster when everyone judges ideas against one shared rubric.
    ==========
    """

    @Test func myClippings() {
        let books = parseMyClippings(clippings)
        #expect(books.map(\.title) == ["Range: Why Generalists Triumph in a Specialized World", "Thinking, Fast and Slow"])
        #expect(books[0].author == "David Epstein")
        #expect(books[0].highlights.count == 1)
        #expect(books[0].highlights[0].page == "112")
        #expect(books[0].highlights[0].note == "use for 1a")
        #expect(books[1].highlights[0].page == "")
    }

    @Test func kindleNotebook() {
        let html = """
        <html><body><div class="bodyContainer"><div class="notebookFor">Notebook Export</div>
        <div class="bookTitle">Range</div><div class="authors">David Epstein</div>
        <div class="sectionHeading">Chapter 5</div>
        <div class="noteHeading">Highlight(<span class="highlight_yellow">yellow</span>) - Chapter 5 &gt; Page 77 · Location 1200</div>
        <div class="noteText">Breadth of experience lets you see analogies others miss.</h3>
        <div class="noteHeading">Note - Chapter 5 &gt; Page 77 · Location 1200</div>
        <div class="noteText">use for 1a</div>
        <div class="noteHeading">Highlight(<span class="highlight_blue">blue</span>) - Page 140 · Location 2300</div>
        <div class="noteText">Match quality matters more than head start &amp; speed.</div>
        </div></body></html>
        """
        let books = parseKindleNotebook(html)
        #expect(books.count == 1)
        #expect(books[0].title == "Range" && books[0].author == "David Epstein")
        #expect(books[0].highlights.map(\.page) == ["77", "140"])
        #expect(books[0].highlights[0].note == "use for 1a")
        #expect(books[0].highlights[1].text == "Match quality matters more than head start & speed.")
    }

    @Test func readwise() throws {
        let json = """
        {"count": 1, "nextPageCursor": null, "results": [{"user_book_id": 1, "title": "Range", "readable_title": "Range",
        "author": "David Epstein", "source": "kindle", "highlights": [
          {"id": 1, "text": "Match quality matters more than head start.", "note": "", "location": 140, "location_type": "page"},
          {"id": 2, "text": "Gone", "location": 3, "location_type": "order", "is_deleted": true},
          {"id": 3, "text": "Wicked learning environments.", "note": "see 3b", "location": 900, "location_type": "location"}]}]}
        """
        let (books, next) = try parseReadwiseExport(Data(json.utf8))
        #expect(next == nil)
        #expect(books[0].origin == "Readwise")
        #expect(books[0].highlights.map(\.page) == ["140", ""])
        #expect(books[0].highlights[1].note == "see 3b")
    }

    @Test func importMakesSlipsOneLiteratureNoteAndSkipsDuplicates() {
        var box = Box.sample(now: 0)
        let lit = box.lit.count, sources = box.sources.count, slips = box.fleeting.count
        let book = HighlightBook(title: "Range", author: "David Epstein", origin: "Kindle", highlights: [
            Highlight(text: "Teams converge faster when everyone judges ideas against one shared rubric.", page: "112"),
            Highlight(text: "Breadth of experience lets you see analogies others miss.", page: "77", note: "use for 1a"),
        ])
        #expect(box.importHighlights(book, picked: book.highlights, now: 1000) == 2)
        #expect(box.sources.count == sources + 1)
        #expect(box.lit.count == lit + 1)
        #expect(box.lit.last!.text == "“Teams converge faster when everyone judges ideas against one shared rubric.” (p. 112)\n“Breadth of experience lets you see analogies others miss.” (p. 77)")
        #expect(box.fleeting.count == slips + 2)
        #expect(box.fleeting[0].text.hasPrefix("“Teams converge"))
        #expect(box.fleeting[1].text.hasSuffix("Your note: use for 1a"))
        #expect(box.fleeting[0].origin == "Kindle · Range")
        // Again: nothing new. A third highlight joins the same literature note.
        #expect(box.importHighlights(book, picked: book.highlights, now: 2000) == 0)
        #expect(book.highlights.allSatisfy { box.hasHighlight($0) })
        let more = Highlight(text: "Match quality matters more than head start.", page: "140")
        #expect(box.importHighlights(book, picked: [more], now: 3000) == 1)
        #expect(box.lit.count == lit + 1)
        #expect(box.lit.last!.text.hasSuffix("(p. 140)"))
        // A quote already in a literature note counts too.
        let seeded = Highlight(text: box.lit[0].text)
        #expect(box.hasHighlight(seeded))
    }
}
