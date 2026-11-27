// M2 (handover section 11): the core rules on the sample data, at a fixed clock.
// Every expected value comes from the handover's M2 table, and was checked against the reference JavaScript.

import Foundation
import Testing
@testable import SlipboxCore

/// The fixed clock the fixtures were made at (Tests/make-fixtures.cjs). The sample's times are offsets from it.
let NOW: Millis = 1_795_000_000_000
let sample = Box.sample(now: NOW)
let live = sample.liveNotes
let byId = sample.liveById

@Suite("M2 · Luhmann IDs")
struct IDTests {
    @Test func sortedIds() {
        #expect(live.map(\.id).joined(separator: " ") == "1 1a 1a1 1a2 1b 2 2a 2a1 2a2 2b 2b1 3 3a 3b 3c 4")
    }
    @Test func compare() {
        #expect(cmpId("1a", "1a1") < 0)
        #expect(cmpId("2", "10") < 0)
        #expect(cmpId("1z", "1aa") < 0)
        #expect(cmpId("2a1", "2a1") == 0)
    }
    @Test(arguments: ["1", "1a", "1a1", "1a1b2"]) func valid(_ id: String) { #expect(isValidId(id)) }
    @Test(arguments: ["a1", "1A", ""]) func invalid(_ id: String) { #expect(!isValidId(id)) }
    @Test func nextChildren() {
        let expected = ["": "5", "1": "1c", "1a": "1a3", "1a1": "1a1a", "2a": "2a3", "2a1": "2a1a", "3": "3d", "3b": "3b1", "4": "4a"]
        for (parent, child) in expected { #expect(nextChild(parent, sample.notes) == child, "nextChild(\(parent.isEmpty ? "root" : parent))") }
    }
    @Test func deletedIdsStayReserved() {
        var box = sample
        _ = box.delete("2a2", now: NOW)
        #expect(nextChild("2a", box.notes) == "2a3")
    }
    @Test func lettersRollOver() {
        #expect(letters(26) == "z")
        #expect(letters(27) == "aa")
        let many = (1...26).map { Note(id: "1" + letters($0), created: 0, edited: 0, visited: 0) }
        #expect(nextChild("1", many) == "1aa")
    }
    @Test func parentsAndLineage() {
        #expect(parentOf("2a1") == "2a")
        #expect(parentOf("1") == "")
        #expect(lineage("2a1") == ["2a1", "2a", "2"])
    }
}

@Suite("M2 · Text matching")
struct TextTests {
    @Test func folding() { #expect(fold("أَحْمَدُ ١٢٣ Édit") == "احمد 123 édit") }
    @Test func folderUnifiesArabicVariants() {
        #expect(fold("إسلام") == fold("اسلام"))        // alef with hamza below
        #expect(fold("مدرسة") == fold("مدرسه"))        // ta marbuta
        #expect(fold("على") == fold("علي"))            // alef maqsura
        #expect(fold("مؤتمر") == fold("موتمر"))        // hamza on waw
        #expect(fold("كتـــاب") == fold("كتاب"))       // tatweel
        #expect(fold("۱۲") == "12")                    // Persian digits
    }
    @Test func cleaningIds() { #expect(toId("٢A 1") == "2a1") }
    @Test func inlineLinks() {
        #expect(inlineLinkIds("See [[1a2]] and [[ ٣C ]].") == ["1a2"])   // uppercase isn't matched, as in LINK_RE
        #expect(inlineLinkIds("See [[1a2]] and [[ ٣c ]].") == ["1a2", "3c"])
        #expect(plain("This is why [[1a2]] matters") == "This is why (1a2) matters")
        #expect(inlineSegments("a [[2a]] b") == [.text("a "), .link(id: "2a"), .text(" b")])
    }
    @Test func truncation() {
        #expect(trunc("   ") == "Untitled")
        #expect(trunc("Cognitive diversity is about how people think", 20) == "Cognitive diversity…")
    }
}

@Suite("M2 · Connections, review and graph")
struct ConnectionTests {
    @Test func reachability() {
        for id in ["1a2", "2a1", "3c"] { #expect(reachable(id, index: sample.index), "\(id)") }
        #expect(!reachable("4", index: sample.index))
    }
    @Test func connectedness() {
        #expect(connected("1a", "1a2", byId: byId))
        #expect(connected("2a", "2a1", byId: byId))
        #expect(!connected("2a2", "3c", byId: byId))
        #expect(!connected("1a2", "2a", byId: byId))
    }
    @Test func review() {
        let r = buildReview(live, index: sample.index)
        #expect(r.noReason.map { "\($0.from)>\($0.to)" } == ["2a1>1a2", "2b1>3c"])
        #expect(r.islands.map(\.id) == ["4"])
        #expect(r.unreachable.map(\.id) == ["4"])
        #expect(r.unchecked.map(\.id) == ["3b", "4"])
        #expect(r.resurface.map(\.id) == ["4", "2", "2b"])
        #expect(r.total == 6)
    }
    @Test func graphAroundOneStep() {
        let g = buildGraph(live, mode: .local, center: "2a1", depth: 1)
        #expect(g.nodes.map(\.id) == ["1a", "1a2", "1b", "2a", "2a1", "3c"])
        #expect(g.edges.count == 7)
    }
    @Test func graphAroundTwoSteps() {
        let g = buildGraph(live, mode: .local, center: "2a1", depth: 2)
        #expect(g.count == 15)
        #expect(g.edges.count == 25)
    }
    @Test func graphWholeBox() {
        let g = buildGraph(live, mode: .whole, center: nil, depth: 1)
        #expect(g.count == 16)
        #expect(g.edges.count == 25)
        #expect(g.edges.filter { $0.kind == .sequence }.count == 12)
        #expect(g.edges.filter { $0.kind == .link }.count == 13)
        #expect(g.edges.filter(\.weak).count == 1)
        #expect(g.nodes.filter(\.island).map(\.id) == ["4"])
    }
    @Test func aLinkEdgeIsWeakOnlyWhenNoLinkHasAReason() {
        // 2a1 → 1a2 has no reason, but 1a2 → 2a1 does: the merged edge is not weak.
        let g = buildGraph(live, mode: .whole, center: nil, depth: 1)
        #expect(g.edges.first { Set([$0.a, $0.b]) == ["2a1", "1a2"] && $0.kind == .link }?.weak == false)
        #expect(g.edges.first { Set([$0.a, $0.b]) == ["2b1", "3c"] }?.weak == true)
    }
}

@Suite("M2 · Time, search, projects, import")
struct MiscTests {
    @Test func relativeTimes() {
        let cases: [(Millis, String)] = [(1, "1 min ago"), (5, "5 min ago"), (180, "3 h ago"), (2 * 1440, "2 days ago"), (60 * 1440, "2 months ago")]
        for (minutes, text) in cases { #expect(ago(NOW - minutes * minuteMs, now: NOW).english == text) }
        #expect(ago(NOW, now: NOW) == .justNow)
    }
    @Test func searchById() { #expect(search("2a", in: sample).notes.map(\.id) == ["2a", "2a1", "2a2"]) }
    @Test func searchByWords() {
        let r = search("divers", in: sample).notes
        #expect(r.map(\.id) == ["1", "1a", "1a1", "1a2", "1b", "2a1", "2a2", "3"])
        #expect(r.prefix(6).allSatisfy { $0.match == .title })
        #expect(r.suffix(2).allSatisfy { $0.match == .body && $0.snippet != nil })
    }
    @Test func searchEmptyShowsRecent() { #expect(search("  ", in: sample).recent == ["2a1", "3b", "3c", "3", "3a"]) }
    @Test func searchFoldsArabicAndDigits() {
        var box = sample
        box.notes[0].title = "الإدارة"
        #expect(search("الاداره", in: box).notes.first?.id == "1")
        #expect(search("٢a", in: box).notes.first?.id == "2a")
    }
    @Test func projectOne() {
        let o = outline(sample.projects[0], liveById: byId)
        #expect(sample.projects[0].title == "When to diversify a design team")
        #expect(o.noteCount == 6 && o.words == 256 && o.gaps == 1)
        #expect(o.rows.contains(.gap(after: "2a2", before: "3c", insertAt: 6)))
        #expect(o.metaEnglish == "6 notes · ~256 words · 1 gap to bridge")
    }
    @Test func projectTwo() {
        let o = outline(sample.projects[1], liveById: byId)
        #expect(o.noteCount == 4 && o.words == 89 && o.gaps == 1)
        #expect(o.rows.contains(.gap(after: "3c", before: "1b", insertAt: 3)))
    }
    @Test func importErrors() {
        #expect(validateImport(["d": ["notes": [["id": "a1"]]]], now: NOW) == .failure(.invalidId("a1")))
        #expect(validateImport(["d": ["notes": [["id": "1"], ["id": "1"]]]], now: NOW) == .failure(.duplicateId("1")))
        #expect(validateImport(["d": [String: Any]()], now: NOW) == .failure(.noNotes))
        #expect(ImportError.invalidId("a1").english == "Note ID \"a1\" isn't a valid Luhmann ID.")
        #expect(ImportError.duplicateId("1").english == "Two notes share the ID 1.")
        #expect(ImportError.noNotes.english == "That file doesn't look like a Slipbox export: no notes found.")
    }
}

