import Testing
@testable import SlipboxCore

@Suite("Item 8 · Notes to pull into a draft")
struct DraftShelfTests {
    static func n(_ id: String, _ links: [String] = []) -> Note {
        Note(id: id, title: id, links: links.map { Link(to: $0) }, created: 0, edited: 0, visited: 0)
    }
    let notes: [Note] = [n("1"), n("1a", ["3"]), n("1a1"), n("1b"), n("2", ["1a"]), n("3")]

    @Test func followsTheNoteBeforeThePosition() {
        let p = Project(id: "p", kind: "Essay", title: "", items: [.note(id: "1"), .note(id: "1a"), .bridge(text: "so")])
        let ids = nextNotesForDraft(p, at: 3, liveNotes: notes).map(\.id)
        // Children of 1a, then 1b after it, then its link 3, then 2 which links to it. 1 is already in.
        #expect(ids == ["1a1", "1b", "3", "2"])
    }

    @Test func fallsBackToTheNotesAfterIt() {
        let p = Project(id: "p", kind: "Essay", title: "", items: [.note(id: "1a1"), .note(id: "1b"), .note(id: "1a")])
        // 1a1 has no children, nothing after it on its line, no links: then what follows it in the box.
        #expect(nextNotesForDraft(p, at: 1, liveNotes: notes).map(\.id) == ["2", "3"])
    }

    @Test func positionCountsOnlyItemsBeforeIt() {
        let p = Project(id: "p", kind: "Essay", title: "", items: [.note(id: "1"), .bridge(text: ""), .note(id: "1a")])
        let ids = nextNotesForDraft(p, at: 2, liveNotes: notes).map(\.id)
        #expect(ids.first == "1b")
        #expect(!ids.contains("1a"))
    }

    @Test func emptyDraftOffersTheFirstNotes() {
        let p = Project(id: "p", kind: "Essay", title: "", items: [])
        #expect(nextNotesForDraft(p, at: 0, liveNotes: notes, limit: 2).map(\.id) == ["1", "1a"])
    }
}
