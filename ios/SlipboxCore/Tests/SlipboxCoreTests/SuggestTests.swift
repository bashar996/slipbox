import Testing
@testable import SlipboxCore

@Suite("Suggested links")
struct SuggestTests {
    func note(_ id: String, _ title: String, _ body: String = "", links: [String] = []) -> Note {
        Note(id: id, title: title, body: body, links: links.map { Link(to: $0, reason: "r") }, created: 0, edited: 0, visited: 0)
    }

    @Test func stemsMeetAndStopWordsDont() {
        #expect(stem("framings") == "framing")
        #expect(stem("theories") == "theory")
        #expect(stem("process") == "process")
        #expect(stem("والتفكير") == "تفكير")
        #expect(!WordBag(note("1", "The and of it")).words.keys.contains("the"))
    }

    @Test func sharedPhrasesRankFirstAndLinkedNotesAreSkipped() {
        let notes = [
            note("1", "Teams need a shared frame", "Without a shared frame convergence turns into friction."),
            note("2", "Judging needs a shared frame", "Convergence asks for a shared frame to judge by."),
            note("3", "Open critique", "In open critique, the loudest framing wins."),
            note("4", "Gardening", "Tomatoes like warm soil."),
            note("5", "Linked already", "A shared frame and convergence again.", links: ["1"]),
            note("1a", "Child shares a frame", "Shared frame, convergence."),
        ] + ["Bread rises slowly", "Rivers carve canyons", "Chess openings matter", "Bees dance directions",
             "Glass is a liquid myth", "Violins need humidity"].enumerated().map { note("9\($0.offset)", $0.element) }
        let s = suggestLinks(for: "1", in: notes)
        #expect(s.first?.id == "2")
        #expect(s.first?.shared.first == "shared frame")
        #expect(!s.contains { ["4", "5", "1a"].contains($0.id) })
        #expect(suggestLinks(for: "1", in: notes, notRelated: [notRelatedKey("2", "1")]).allSatisfy { $0.id != "2" })
    }

    @Test func theSampleBoxOffersSomethingForEveryLinkedNote() {
        let box = Box.sample(now: 0)
        let s = suggestLinks(for: "2a1", in: box.liveNotes)
        #expect(!s.isEmpty)
        #expect(s.allSatisfy { (1...3).contains($0.strength) && !$0.shared.isEmpty })
    }
}
