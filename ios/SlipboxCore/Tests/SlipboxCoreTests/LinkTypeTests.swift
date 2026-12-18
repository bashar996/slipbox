// Link types (build list item 4): optional on every link, carried by sync and backups in the same form as
// desktop/src/core.js, and old links stay untyped.

import Foundation
import Testing
@testable import SlipboxCore

private func note(_ id: String, links: [Link] = []) -> Note {
    Note(id: id, title: "Note \(id)", body: "", links: links, created: 1, edited: 1, visited: 1)
}

@Suite("Link types")
struct LinkTypeTests {
    @Test func oldLinksReadAsUntypedAndAreWrittenAsBefore() throws {
        let old = try JSONDecoder().decode(Link.self, from: Data(#"{"to":"2a","reason":"why"}"#.utf8))
        #expect(old == Link(to: "2a", reason: "why"))
        #expect(old.type == nil)
        let written = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        #expect(Set(written.keys) == ["to", "reason"])
    }

    @Test func aTypeTravelsThroughJSONSyncAndBackups() throws {
        let link = Link(to: "3b", reason: "framing wins", type: .contradicts)
        let data = try JSONEncoder().encode(link)
        #expect(try JSONDecoder().decode(Link.self, from: data) == link)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        #expect(json["type"] as? String == "contradicts")

        // A Firestore document from either app.
        let doc: [String: Any] = ["id": "2a1", "title": "T", "links": [["to": "3b", "reason": "r", "type": "supports"], ["to": "1a", "reason": ""]]]
        guard case .note(let n)? = SyncItem(collection: .notes, json: doc, now: 1) else { Issue.record("no note"); return }
        #expect(n.links.map(\.type) == [.supports, nil])
        #expect((SyncItem.note(n).json()["links"] as? [[String: Any]])?.first?["type"] as? String == "supports")
    }

    @Test func anUnknownTypeReadsAsUntypedInsteadOfLosingTheNote() throws {
        let decoded = try JSONDecoder().decode(Link.self, from: Data(#"{"to":"2a","reason":"","type":"refutes"}"#.utf8))
        #expect(decoded.type == nil)
        let box = migrate(["notes": [["id": "1", "links": [["to": "2", "type": "refutes"], ["to": "3", "type": 7]]]]], now: 1)
        #expect(box.notes.first?.links.map(\.type) == [nil, nil])
    }

    @Test func setLinkTypeSetsAndClears() {
        var box = Box(notes: [note("1", links: [Link(to: "2", reason: "r")]), note("2")])
        box.setLinkType(from: "1", to: "2", type: .extends, now: 5)
        #expect(box.notes[0].links[0].type == .extends)
        #expect(box.notes[0].edited == 5)
        box.setLinkType(from: "1", to: "2", type: nil, now: 6)
        #expect(box.notes[0].links[0].type == nil)
    }

    @Test func graphEdgesCarryThePairsType() {
        let notes = [note("1", links: [Link(to: "2", reason: "r")]), note("2", links: [Link(to: "1", reason: "", type: .example)]), note("3", links: [Link(to: "1")])]
        let g = buildGraph(notes, mode: .whole, center: nil, depth: 1)
        let typeOf = { (a: String, b: String) in g.edges.first { $0.kind == .link && Set([$0.a, $0.b]) == [a, b] }?.type }
        #expect(typeOf("1", "2") == .example)
        #expect(typeOf("1", "3") == nil)
    }

    @Test func aContradictionStaysOpenUntilANoteLinksToBothSides() {
        var notes = [note("2a1", links: [Link(to: "3b", reason: "which holds in a crit?", type: .contradicts)]),
                     note("3b", links: [Link(to: "2a1", type: .contradicts)]),
                     note("4")]
        #expect(openContradictions(notes) == [.init(from: "2a1", to: "3b", reason: "which holds in a crit?")])
        #expect(buildReview(notes, index: []).contradictions.count == 1)

        notes[2].links = [Link(to: "2a1"), Link(to: "3b")]
        #expect(openContradictions(notes).isEmpty)

        // Other link types are not contradictions, and a link to a deleted note doesn't count.
        #expect(openContradictions([note("1", links: [Link(to: "2", type: .supports)]), note("2")]).isEmpty)
        #expect(openContradictions([note("1", links: [Link(to: "9", type: .contradicts)])]).isEmpty)
    }
}
