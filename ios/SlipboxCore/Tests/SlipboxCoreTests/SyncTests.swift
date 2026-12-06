// The sync rules, ported from desktop/src/sync/model.test.mjs so the phone and the computers merge the same way,
// plus checks that the phone reads the desktop app's Firestore documents unchanged.

import Foundation
import Testing
@testable import SlipboxCore

private func note(_ id: String, title: String? = nil, body: String = "", created: Millis = 1, edited: Millis = 1, links: [Link] = []) -> Note {
    Note(id: id, title: title ?? "Note \(id)", body: body, links: links, created: created, edited: edited, visited: 1)
}

@Suite("Sync · rules shared with the desktop app")
struct SyncRuleTests {
    @Test func diffTurnsLocalChangesIntoWritesAndNothingElse() {
        let a = Box(notes: [note("1"), note("2")], index: [IndexEntry(term: "A/B", ids: ["1"])])
        let shadow = a.syncMaps
        #expect(syncDiff(shadow: shadow, box: a).isEmpty)
        var b = a; b.notes = [{ var n = a.notes[0]; n.title = "Changed"; return n }()]
        let ops = syncDiff(shadow: shadow, box: b).map { "\($0.collection.rawValue)/\($0.docId)/\({ if case .delete = $0 { "del" } else { "set" } }($0))" }
        #expect(ops == ["notes/1/set", "notes/2/del"])
        #expect(SyncItem.index(IndexEntry(term: "A/B", ids: [])).docId == "A%2FB")
    }

    @Test func applyRemoteAddsUpdatesDeletesAndKeepsANewerLocalNote() {
        let a = Box(notes: [note("1", edited: 50), note("2")], fleeting: [Fleeting(id: "f1", text: "old", origin: "Mobile", ts: 1)])
        let out = applyRemote(a, [
            .set(.note(note("1", title: "stale", edited: 10))),
            .set(.note(note("3"))),
            .delete(.notes, id: "2"),
            .set(.fleeting(Fleeting(id: "f2", text: "new", origin: "Desktop", ts: 2)))
        ])!
        #expect(out.notes.first { $0.id == "1" }?.title == "Note 1", "a stale remote edit doesn't overwrite a newer local one")
        #expect(out.notes.map(\.id).sorted() == ["1", "3"])
        #expect(out.fleeting.map(\.id) == ["f2", "f1"], "the inbox stays newest first")
        #expect(applyRemote(out, [.set(.note(note("3")))]) == nil, "an echo of what we have changes nothing")
    }

    @Test func firstSyncAnEmptySideTakesTheOther() {
        let sample = Box.sample(now: NOW)
        #expect(mergeFirstSync(local: .empty, cloud: sample).box == sample)
        #expect(mergeFirstSync(local: sample, cloud: .empty).box == sample)
    }

    @Test func firstSyncMergesBothAndKeepsTheNewerCopyOfASharedNote() {
        let local = Box(notes: [note("1", title: "local newer", edited: 9), note("2")], sources: [Source(id: "s1", author: "A", year: "", title: "Mine", kind: "Book")])
        let cloud = Box(notes: [note("1", title: "cloud older", edited: 5), note("3")], sources: [Source(id: "s2", author: "B", year: "", title: "Theirs", kind: "Book")])
        let (out, renamed) = mergeFirstSync(local: local, cloud: cloud)
        #expect(renamed.isEmpty)
        #expect(sortedIds(out.notes.map(\.id)) == ["1", "2", "3"])
        #expect(out.notes.first { $0.id == "1" }?.title == "local newer")
        #expect(out.sources.map(\.id).sorted() == ["s1", "s2"])
    }

    @Test func twoDifferentNotesFiledUnderTheSameIdAreBothKept() {
        let local = Box(
            notes: [note("2a"), note("2a3", title: "Filed here", created: 100, links: [Link(to: "2a")]), note("1", body: "See [[2a3]].", links: [Link(to: "2a3", reason: "why")])],
            index: [IndexEntry(term: "X", ids: ["2a3"])],
            projects: [Project(id: "p", kind: "Essay", title: "P", items: [.note(id: "2a3")])])
        let cloud = Box(notes: [note("2a"), note("2a3", title: "Filed there", created: 200)])
        let (out, renamed) = mergeFirstSync(local: local, cloud: cloud)
        #expect(renamed.map { "\($0.0)>\($0.1)" } == ["2a3>2a4"])
        #expect(out.notes.first { $0.id == "2a3" }?.title == "Filed there")
        #expect(out.notes.first { $0.id == "2a4" }?.title == "Filed here")
        let one = out.notes.first { $0.id == "1" }!
        #expect(one.links[0].to == "2a4" && one.body == "See [[2a4]].", "links and inline links follow the moved note")
        #expect(out.index[0].ids == ["2a4"] && out.projects[0].items == [.note(id: "2a4")])
    }

    @Test func theSameClashArrivingLiveMovesTheLocalNoteAside() {
        let local = Box(notes: [note("2a"), note("2a3", title: "Mine", created: 100)])
        let change = SyncChange.set(.note(note("2a3", title: "Theirs", created: 200)))
        let (moved, renamed) = resolveIdClash(local, [change])
        #expect(renamed.map { "\($0.0)>\($0.1)" } == ["2a3>2a4"])
        let out = applyRemote(moved, [change])!
        #expect(out.notes.map { "\($0.id):\($0.title)" }.sorted() == ["2a3:Theirs", "2a4:Mine", "2a:Note 2a"])
        #expect(resolveIdClash(local, [.set(.note(note("2a3", title: "Edited", created: 100)))]).renamed.isEmpty, "an edit of the same note is not a clash")
    }
}

@Suite("Sync · the desktop app's documents")
struct SyncCompatibilityTests {
    /// The desktop writes each item's JSON as the document (toDoc), which is what a web backup holds item by item.
    @Test func everyDesktopDocumentReadsAsTheSameItem() throws {
        let d = (try JSONSerialization.jsonObject(with: try fixture("web-backup.json")) as! [String: Any])["d"] as! [String: Any]
        let sample = Box.sample(now: NOW).syncMaps
        var count = 0
        for col in SyncCollection.allCases {
            for doc in d[col.rawValue] as! [[String: Any]] {
                let item = try #require(SyncItem(collection: col, json: doc, now: NOW))
                #expect(sample[col]?[item.docId] == item, "\(col.rawValue)/\(item.docId)")
                #expect(SyncItem(collection: col, json: item.json(), now: NOW) == item, "round trip \(col.rawValue)/\(item.docId)")
                count += 1
            }
        }
        #expect(count == 16 + 7 + 8 + 8 + 5 + 2)
    }
    @Test func aBoxBuiltFromDocumentsMatchesTheBox() {
        let sample = Box.sample(now: NOW)
        let rebuilt = Box(syncItems: SyncCollection.allCases.flatMap { sample.syncItems[$0]! }.shuffled())
        #expect(rebuilt.syncMaps == sample.syncMaps, "same items")
        #expect(rebuilt.fleeting.map(\.id) == sample.fleeting.sorted { $0.ts > $1.ts }.map(\.id), "inbox newest first")
        #expect(syncDiff(shadow: rebuilt.syncMaps, box: sample).isEmpty, "nothing to push")
    }
    @Test func documentIdsMatchTheDesktop() {
        // Values from JavaScript's encodeURIComponent.
        #expect(encodeURIComponentJS("فكرة") == "%D9%81%D9%83%D8%B1%D8%A9")
        #expect(encodeURIComponentJS("A/B (x)") == "A%2FB%20(x)")
        #expect(encodeURIComponentJS("Design process") == "Design%20process")
    }
    @Test func phoneDocumentsUseTheDesktopKeys() {
        let n = SyncItem.note(Box.sample(now: NOW).notes[0]).json()
        #expect(Set(n.keys) == ["id", "title", "body", "source", "page", "links", "ownWords", "oneIdea", "created", "edited", "visited"])
        let p = SyncItem.project(Box.sample(now: NOW).projects[0]).json()
        #expect(((p["items"] as! [[String: Any]])[2])["t"] as? String == "b")
    }
}
