// The parts of M3, M5, M6 and M8 (handover section 11) that are rules rather than screens.
// The screen-level halves of those milestones need the app and the Duo simulator.

import Foundation
import Testing
@testable import SlipboxCore

func fixture(_ name: String) throws -> Data {
    let url = try #require(Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"))
    return try Data(contentsOf: url)
}

@Suite("M3 · Backup")
struct BackupTests {
    @Test func webBackupImports() throws {
        let box = try importBackup(try fixture("web-backup.json"), now: NOW).get()
        #expect(box.notes.count == 16 && box.fleeting.count == 7 && box.sources.count == 8)
        #expect(box.lit.count == 8 && box.index.count == 5 && box.projects.count == 2)
        #expect(box == sample, "the web app's export of the sample is the same box as Box.sample")
    }
    @Test func roundTripIsIdenticalApartFromExportedAt() throws {
        let first = try encodeBackup(sample, exportedAt: Date(timeIntervalSince1970: 1))
        let again = try importBackup(first, now: NOW).get()
        let second = try encodeBackup(again, exportedAt: Date(timeIntervalSince1970: 2))
        func dropExportedAt(_ d: Data) throws -> String {
            var o = try JSONSerialization.jsonObject(with: d) as! [String: Any]; o["exportedAt"] = nil
            return String(decoding: try JSONSerialization.data(withJSONObject: o, options: [.sortedKeys]), as: UTF8.self)
        }
        #expect(try dropExportedAt(first) == dropExportedAt(second))
        #expect(first != second)
    }
    @Test func iosBackupReadsInTheWebFormat() throws {
        let data = try encodeBackup(sample, exportedAt: Date(timeIntervalSince1970: 1_795_000_000))
        let o = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        #expect(o["app"] as? String == "slipbox" && o["version"] as? Int == 2)
        let d = o["d"] as! [String: Any]
        #expect(Set(d.keys) == ["notes", "fleeting", "sources", "lit", "index", "projects"])
        let note = (d["notes"] as! [[String: Any]])[0]
        #expect(Set(note.keys) == ["id", "title", "body", "source", "page", "links", "ownWords", "oneIdea", "created", "edited", "visited"])
        let item = ((d["projects"] as! [[String: Any]])[0]["items"] as! [[String: Any]])[2]
        #expect(item["t"] as? String == "b" && item["text"] is String)
    }
    @Test func deletedNoteKeepsItsIdAfterSaveAndReload() throws {
        var box = sample
        _ = box.delete("2a2", now: NOW)
        let reloaded = try importBackup(try encodeBackup(box, exportedAt: Date()), now: NOW).get()
        #expect(reloaded.notes.first { $0.id == "2a2" }?.deleted == true)
        #expect(nextChild("2a", reloaded.notes) == "2a3")
    }
    @Test func migrateFillsGapsAndUpgradesOldProjects() {
        let old: [String: Any] = ["notes": [["id": "1", "links": [["to": "2"], ["reason": "no target"]]]], "projects": [["id": "p", "title": "Old", "ids": ["1"]]]]
        let box = try! validateImport(old, now: NOW).get()
        #expect(box.notes[0].links == [Link(to: "2", reason: "")])
        #expect(box.notes[0].created == NOW && box.fleeting.isEmpty)
        #expect(box.projects[0].items == [.note(id: "1")])
    }
    @Test func fileName() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC")!
        #expect(backupFileName(on: Date(timeIntervalSince1970: 1_796_342_400), calendar: cal) == "slipbox-2026-12-04.json")
    }
}

@Suite("M5 · Box rules")
struct BoxRuleTests {
    @Test func checksOn2a1() {
        let checks = noteChecks(byId["2a1"]!, liveById: byId, index: sample.index)
        #expect(checks.filter(\.done).count == 4)
        let why = checks.first { $0.kind == .everyLinkSaysWhy }!
        #expect(!why.done && why.hint == "1 link without a reason")
    }
    @Test func typingAnInlineLinkAddsItOnce() {
        var box = sample
        box.editNote("2a1", now: NOW) { $0.body += " See also [[3c]]." }
        box.finishEditing("2a1", now: NOW)
        box.finishEditing("2a1", now: NOW)
        #expect(box.notes.first { $0.id == "2a1" }!.links.filter { $0.to == "3c" } == [Link(to: "3c", reason: "")])
    }
    @Test func finishingEditTrimsTitleAndDropsPrompt() {
        var box = sample
        let id = box.createNote("2a1a", prompt: "What follows? (on 2a1)", now: NOW)
        box.editNote(id, now: NOW) { $0.title = "  A claim  "; $0.body = "Links to [[2a1]] and to itself [[2a1a]] and to [[9z]]." }
        box.finishEditing(id, now: NOW)
        let n = box.notes.first { $0.id == id }!
        #expect(n.title == "A claim" && n.prompt == nil && n.links == [Link(to: "2a1")])
    }
    @Test func aReasonClearsReviewAndTheDottedEdge() {
        var box = sample
        box.setReason(from: "2b1", to: "3c", reason: "Sketching alone is silent ideation.", now: NOW)
        #expect(!buildReview(box.liveNotes, index: box.index).noReason.contains { $0.from == "2b1" })
        let g = buildGraph(box.liveNotes, mode: .whole, center: nil, depth: 1)
        #expect(g.edges.first { Set([$0.a, $0.b]) == ["2b1", "3c"] }?.weak == false)
    }
    @Test func split() {
        var box = sample
        let draft = box.splitDraft("2a1")!
        #expect(draft.newId == "2a1a" && draft.moves.hasPrefix("So the payoff is uneven."))
        let newId = box.split("2a1", stays: draft.stays, newTitle: "The payoff is uneven", moves: draft.moves, now: NOW)
        #expect(newId == "2a1a")
        let n = box.notes.first { $0.id == "2a1a" }!, o = box.notes.first { $0.id == "2a1" }!
        #expect(n.links == [Link(to: "2a1", reason: "Split from 2a1.")] && n.oneIdea && n.source == "page2007" && n.page == "162" && n.ownWords)
        #expect(o.oneIdea && !o.body.contains("payoff is uneven"))
        #expect(box.split("2a1", stays: "x", newTitle: " ", moves: "y", now: NOW) == nil)
    }
    @Test func deleteAndUndo() {
        var box = sample
        #expect(box.deleteMessageEnglish("2a") == "2 notes follow it in the sequence and 1 note links to it. The ID 2a stays reserved so the sequence never shifts; links to it will show as deleted.")
        let opened = box.delete("2a", now: NOW)
        #expect(opened == "2")
        #expect(box.linkTargetState("2a") == .deleted && box.linkTargetState("9z") == .missing)
        box.undelete("2a")
        #expect(box.liveById["2a"] != nil && box == sample)
    }
    @Test func emptyNewNoteIsRemovedOnLeave() {
        var box = sample
        let id = box.createNote(nextChild("4", box.notes), now: NOW)
        let removed = box.removeIfEmpty(id), kept = !box.removeIfEmpty("2a1")
        #expect(removed && kept && !box.notes.contains { $0.id == id })
    }
    @Test func coaching() {
        #expect(coachingShows(.strong) == (true, true))
        #expect(coachingShows(.light) == (true, false))
        #expect(coachingShows(.off) == (false, false))
    }
}

@Suite("M6 · Capture and processing rules")
struct InboxRuleTests {
    @Test func captureGoesFirst() {
        var box = sample
        #expect(box.capture("   ", dictated: false, now: NOW) == nil)
        box.capture("  a new thought ", dictated: true, now: NOW)
        #expect(box.fleeting[0].text == "a new thought" && box.fleeting[0].origin == "Mobile · voice" && box.fleeting.count == 8)
    }
    @Test func statusLineWalksTheConditionsInOrder() {
        let slip = sample.fleeting[0]
        var d = ProcessDraft(fid: slip.id)
        func status() -> ProcessStatus { evaluateProcess(d, slip: slip, box: sample).status }
        #expect(status() == .needClaim)
        d.title = "Diversity helps early, slows later"
        #expect(status() == .needExplanation)
        d.body = "Divergent phases gain from many framings; convergent ones pay for them in friction."
        #expect(status() == .needPlacement)
        d.parent = "2a"
        #expect(status() == .needLink)
        d.links = [Link(to: "2a1")]
        #expect(status() == .readyButReasonMissing && evaluateProcess(d, slip: slip, box: sample).canFile)
        d.links[0].reason = "Same idea, seen from the slip."
        #expect(status() == .ready)
        d.body += " " + slip.text
        #expect(status() == .rephrase && !evaluateProcess(d, slip: slip, box: sample).canFile)
    }
    @Test func candidatesAndFiling() {
        var box = sample
        let slip = box.fleeting[0]
        var d = ProcessDraft(fid: slip.id)
        let ev = evaluateProcess(d, slip: slip, box: box)
        #expect(ev.candidates.count == 9 && ev.candidates.last == PlacementCandidate(parent: "", becomes: "5"))
        #expect(ev.candidates.first { $0.parent == "2a" }?.becomes == "2a3")   // "after 2a · becomes 2a3"
        d.q = "2a"
        #expect(evaluateProcess(d, slip: slip, box: box).candidates.map(\.parent) == ["2a", "2a1", "2a2", ""])
        d.title = "Diversity helps early, slows later"; d.body = "Divergent phases gain from many framings; convergent ones pay."; d.parent = "2a"; d.links = [Link(to: "2a1", reason: "Same idea.")]
        let filed = box.file(d, now: NOW)
        #expect(filed == .success("2a3"))
        #expect(box.fleeting.count == 6 && !box.fleeting.contains { $0.id == slip.id })
        let n = box.notes.first { $0.id == "2a3" }!
        #expect(n.ownWords && !n.oneIdea)
    }
    @Test func firstNoteNeedsNoLink() {
        var box = Box.empty
        box.capture("my very first thought", dictated: false, now: NOW)
        var d = ProcessDraft(fid: box.fleeting[0].id)
        d.title = "A claim"; d.body = "An explanation that is long enough."; d.parent = ""
        let ev = evaluateProcess(d, slip: box.fleeting[0], box: box)
        #expect(!ev.needsLinks && ev.canFile && ev.newId == "1")
    }
    @Test func discardAndUndo() {
        var box = sample
        let (slip, pos) = box.discardSlip("f3")!
        #expect(pos == 2 && box.fleeting.count == 6)
        box.restoreSlip(slip, at: pos)
        #expect(box == sample)
    }
    @Test func staleSlips() {
        #expect(slipAge(sample.fleeting[0], now: NOW) == (1, false))
        #expect(slipAge(sample.fleeting[5], now: NOW) == (5, true))
    }
}

@Suite("M8 · Library rules")
struct LibraryRuleTests {
    @Test func literatureLimits() {
        let long = String(repeating: "a", count: 281), tooLong = String(repeating: "a", count: 601)
        #expect(evaluateLitDraft(source: "page2007", text: long, page: "1").warning == .tooLong)
        var box = sample
        let saved = box.saveLitNote(source: "page2007", text: long, page: "1"), refused = box.saveLitNote(source: "page2007", text: tooLong, page: "1")
        #expect(saved == "L-51" && refused == nil)
        #expect(evaluateLitDraft(source: "page2007", text: "“The situation talks back.”", page: "3").warning == .looksLikeQuote)
        #expect(evaluateLitDraft(source: "page2007", text: "In my words", page: "").warning == .noPage)
        #expect(!evaluateLitDraft(source: "", text: "In my words", page: "").canSave)
    }
    @Test func develop() {
        var box = sample
        let d = box.develop("L-21", now: NOW)!
        #expect(box.fleeting[0].text == "From L-21: Designers learn what the problem is by trying out solutions, not by analysing first.")
        #expect(box.fleeting[0].origin == "Literature note" && d.source == "cross2006" && d.fid == box.fleeting[0].id)
    }
    @Test func sources() {
        func err(_ t: String, _ a: String, _ y: String) -> SourceError? {
            if case .failure(let e) = validateNewSource(title: t, author: a, year: y, kind: "Book", existing: sample.sources, id: "s1") { return e.error }; return nil
        }
        #expect(err("the difference", "scott e. page", "") == .duplicate)
        #expect(err("New", "Me", "20") == .badYear)
        #expect(err("  ", "Me", "2017") == .needsTitle)
        #expect(err("New", "Me", "٢٠١٧") == nil)
        if case .success(let s) = validateNewSource(title: "New", author: " ", year: "", kind: "Talk", existing: [], id: "s1") { #expect(s.author == "Unknown") }
    }
    @Test func removingASourceStatesItsImpact() {
        var box = sample
        #expect(box.sourceImpact("page2007") == (2, 4))
        box.removeSource("page2007")
        #expect(!box.lit.contains { $0.src == "page2007" } && !box.notes.contains { $0.source == "page2007" })
    }
    @Test func index() {
        var box = sample
        let dup = box.addIndexTerm("cognitive DIVERSITY"), added = box.addIndexTerm("Sketching")
        #expect(dup == "\"cognitive DIVERSITY\" is already an entry.")
        #expect(added == nil && box.index.map(\.term).contains("Sketching"))
        box.index[0].ids = ["1", "1a", "1a1", "1a2", "1b"]
        #expect(indexEntryHasTooMany(box.index[0], liveById: byId))
    }
    @Test func addingABridgeClosesTheGap() {
        var box = sample
        box.insertBridge(in: "p1", at: 6)
        let o = outline(box.projects[0], liveById: box.liveById)
        #expect(o.gaps == 0 && o.metaEnglish == "6 notes · ~256 words")
    }
    @Test func markdownMatchesTheWebApp() throws {
        #expect(projectMarkdown(sample.projects[0], sample) == String(decoding: try fixture("project-p1.md"), as: UTF8.self))
        #expect(projectMarkdown(sample.projects[1], sample) == String(decoding: try fixture("project-p2.md"), as: UTF8.self))
        #expect(boxMarkdown(sample) == String(decoding: try fixture("box.md"), as: UTF8.self))
        #expect(projectFileName(sample.projects[0]) == "when-to-diversify-a-design-team.md")
        #expect(projectFileName(Project(id: "x", kind: "Essay", title: "!!", items: [])) == "draft.md")
    }
    @Test func settingsStats() { #expect(sample.statsEnglish == "16 notes · 7 in inbox · 8 sources · 8 literature notes") }
}

