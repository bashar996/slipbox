// The optional Link on a source: what's accepted, how it's saved, and that it survives an import and a sync
// round trip. The same cases run on the desktop in desktop/src/core.test.mjs.

import Foundation
import Testing
@testable import SlipboxCore

@Suite("Sources · optional link")
struct SourceLinkTests {
    private func norm(_ s: String) -> String?? {
        switch normalizeSourceLink(s) { case .success(let u): return .some(u); case .failure: return .none }
    }

    @Test func acceptsAndTidiesWebAddresses() {
        #expect(norm("") == .some(nil))
        #expect(norm("   ") == .some(nil))
        #expect(norm("https://example.com/a?b=1") == .some("https://example.com/a?b=1"))
        #expect(norm(" example.com ") == .some("https://example.com"))
        #expect(norm("www.example.org/book") == .some("https://www.example.org/book"))
        #expect(norm("http://example.com:8080/x") == .some("http://example.com:8080/x"))
        #expect(norm("example.com:8080/x") == .some("https://example.com:8080/x"))
        #expect(norm("10.1145/3290605.3300233") == .some("https://doi.org/10.1145/3290605.3300233"))
        #expect(norm("doi: 10.1000/xyz") == .some("https://doi.org/10.1000/xyz"))
    }

    @Test func refusesWhatIsNotAWebAddress() {
        for bad in ["hello", "javascript:alert(1)", "file:///etc/passwd", "ftp://example.com", "two words.com", "https://user@evil.com", "mailto:a@b.co"] {
            #expect(norm(bad) == .none, "\(bad)")
        }
    }

    @Test func addFormSavesTheLinkAndReportsABadOne() {
        if case .success(let s) = validateNewSource(title: "T", author: "A", year: "", kind: "Book", url: "example.com", existing: [], id: "s1") {
            #expect(s.url == "https://example.com")
        } else { Issue.record("expected success") }
        if case .success(let s) = validateNewSource(title: "T", author: "A", year: "", kind: "Book", existing: [], id: "s1") {
            #expect(s.url == nil)
        } else { Issue.record("expected success") }
        if case .failure(let e) = validateNewSource(title: "T", author: "A", year: "", kind: "Book", url: "nope", existing: [], id: "s1") {
            #expect(e.error == .badLink)
        } else { Issue.record("expected failure") }
    }

    @Test func setSourceLinkEditsAndClears() {
        var box = Box(sources: [Source(id: "s1", author: "A", year: "", title: "T", kind: "Book")])
        #expect(box.setSourceLink("s1", "example.com") == nil)
        #expect(box.sources[0].url == "https://example.com")
        #expect(box.setSourceLink("s1", "not a link") == .badLink)
        #expect(box.sources[0].url == "https://example.com")
        #expect(box.setSourceLink("s1", "") == nil)
        #expect(box.sources[0].url == nil)
    }

    @Test func linkSurvivesImportAndSyncAndIsLeftOutWhenEmpty() throws {
        let withLink = Source(id: "s1", author: "A", year: "", title: "T", kind: "Book", url: "https://example.com")
        let json = SyncItem.source(withLink).json()
        #expect(json["url"] as? String == "https://example.com")
        #expect(SyncItem(collection: .sources, json: json, now: 1) == .source(withLink))
        // A desktop document from before the field existed reads as no link, and writes no "url" key back.
        let old: [String: Any] = ["id": "s2", "author": "B", "year": "2001", "title": "Old", "kind": "Paper"]
        guard case .source(let s)? = SyncItem(collection: .sources, json: old, now: 1) else { Issue.record("unreadable"); return }
        #expect(s.url == nil)
        #expect(SyncItem.source(s).json()["url"] == nil)
        #expect(Source(id: "x", author: "", year: "", title: "", kind: "Book", url: "").url == nil)
    }

    @Test func labelIsTheHost() {
        #expect(sourceLinkLabel("https://www.example.org/book") == "example.org")
        #expect(sourceLinkLabel("https://doi.org/10.1000/xyz") == "doi.org")
    }
}
