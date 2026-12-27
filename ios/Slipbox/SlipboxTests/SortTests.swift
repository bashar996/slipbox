import Testing
import SlipboxCore
@testable import SlipboxKit

/// Item 7: dropping a slip on a note (or picking one from its menu) starts Process with that step done.
@MainActor
@Suite("Item 7 · Sort")
struct SortTests {
    @Test func fileUnderSetsThePlaceAndSwitchesToProcess() {
        let app = AppState()
        app.inboxMode = .sort
        app.sort("f1", .file, to: "2a")
        #expect(app.processing?.fid == "f1")
        #expect(app.processing?.parent == "2a")
        #expect(app.processing?.q == "2a")
        #expect(app.inboxMode == .process)
    }

    @Test func linkToAddsOneLinkAndKeepsTheDraft() {
        let app = AppState()
        app.process("f1")
        app.processing?.title = "A claim"
        app.sort("f1", .link, to: "1b")
        app.sort("f1", .link, to: "1b")
        #expect(app.processing?.title == "A claim")
        #expect(app.processing?.links.map(\.to) == ["1b"])
        #expect(app.processing?.links.first?.reason == "")
    }

    @Test func anotherSlipStartsAFreshDraft() {
        let app = AppState()
        app.process("f1")
        app.processing?.title = "A claim"
        app.sort("f2", .file, to: "3")
        #expect(app.processing?.fid == "f2")
        #expect(app.processing?.title == "")
    }
}
