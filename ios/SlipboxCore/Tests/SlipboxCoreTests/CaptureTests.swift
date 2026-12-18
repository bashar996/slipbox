// Capture from anywhere: origins, the queue extensions write to, and the widgets' snapshot.

import Foundation
import Testing
@testable import SlipboxCore

@Suite("Capture from anywhere")
struct CaptureTests {
    private let now: Millis = 1_766_000_000_000

    @Test func originLabelsRoundTripToKinds() {
        #expect(CaptureOrigin.siri.label == "Siri")
        #expect(CaptureOrigin.shared(app: "Safari").label == "Shared from Safari")
        #expect(CaptureOrigin.shared(app: nil).label == "Shared")
        for o in [CaptureOrigin.mobile, .mobileVoice, .siri, .actionButton, .lockScreen, .controlCenter, .shortcuts, .camera] {
            #expect(OriginKind(label: o.label) != .other, "\(o.label)")
        }
        #expect(OriginKind(label: "Shared from Books") == .shared)
        #expect(OriginKind(label: "Web clip") == .web)
        #expect(OriginKind(label: "Something new") == .other)
    }

    @Test func captureWithOriginKeepsNewestFirstAndUniqueIds() {
        var box = Box()
        let a = box.capture("first", origin: .siri, now: now)
        let b = box.capture("  second ", origin: .lockScreen, now: now)
        #expect(a?.id == "f\(now)")
        #expect(b?.id == "f\(now + 1)")
        #expect(b?.text == "second")
        #expect(box.capture("   ", origin: .siri, now: now) == nil)
        // An older queued slip goes below newer ones.
        box.capture("older", origin: .controlCenter, now: now - 10_000)
        #expect(box.fleeting.map(\.text) == ["second", "first", "older"])
        #expect(box.fleeting.last?.origin == "Control Center")
    }

    @Test func queueRoundTripsIntoTheInbox() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "q-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let q = CaptureQueue(folder: dir)
        try q.add("from the share sheet", origin: .shared(app: "Safari"), now: now)
        try q.add("from the lock screen", origin: .lockScreen, now: now + 5)
        #expect(try q.add("  ", origin: .siri, now: now) == nil)
        #expect(q.pending().count == 2)
        var box = Box.sample(now: now)
        let before = box.fleeting.count
        let added = q.drain(into: &box)
        #expect(added.map(\.origin) == ["Shared from Safari", "Lock Screen"])
        #expect(box.fleeting.count == before + 2)
        #expect(box.fleeting.first?.text == "from the lock screen")
        #expect(q.pending().isEmpty)
        // Draining again adds nothing.
        #expect(q.drain(into: &box).isEmpty)
    }

    @Test func widgetSnapshotCountsAndPicksNotesToRevisit() {
        let box = Box.sample(now: now)
        let s = box.widgetSnapshot(now: now)
        #expect(s.inbox == box.fleeting.count)
        #expect(s.stale == box.fleeting.filter { slipAge($0, now: now).stale }.count)
        #expect(s.revisit.count <= 7)
        #expect(s.revisit.map(\.touched) == s.revisit.map(\.touched).sorted())
        let data = try! JSONEncoder().encode(s)
        #expect(try! JSONDecoder().decode(WidgetSnapshot.self, from: data) == s)
    }

    @Test func editingCountsAsTouched() {
        var box = Box.sample(now: now)
        let oldest = box.widgetSnapshot(now: now).revisit[0].id
        let i = box.notes.firstIndex { $0.id == oldest }!
        box.notes[i].edited = now
        #expect(!box.widgetSnapshot(now: now).revisit.contains { $0.id == oldest })
    }

    @Test func revisitGoesThroughOneADayAndAnotherSkips() {
        let card = { (id: String) in WidgetSnapshot.NoteCard(id: id, title: id, body: "", links: 0, touched: 0) }
        let s = WidgetSnapshot(inbox: 0, stale: 0, revisit: ["a", "b", "c"].map(card), written: 0)
        #expect((0..<4).map { s.revisitCard(day: $0, skip: 0)!.id } == ["a", "b", "c", "a"])
        #expect(s.revisitCard(day: 1, skip: 1)?.id == "c")
        #expect(s.revisitCard(day: -1, skip: 0)?.id == "c")
        #expect(WidgetSnapshot(inbox: 0, stale: 0, revisit: [], written: 0).revisitCard(day: 3, skip: 0) == nil)
        #expect(card("x").daysUntouched(now: 41 * 86_400_000 + 5) == 41)
    }

    @Test func dayChangesAtLocalMidnight() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        let late = cal.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 23, minute: 59))!
        let early = cal.date(from: DateComponents(year: 2026, month: 12, day: 19, hour: 0, minute: 1))!
        #expect(WidgetSnapshot.day(early, calendar: cal) == WidgetSnapshot.day(late, calendar: cal) + 1)
    }
}

@Suite("Share sheet")
struct ShareSheetTests {
    @Test func composesThoughtQuoteAndSource() {
        let clip = SharedClip(quote: "“In open critique, the first confident framing tends to become everyone’s framing.”",
                              title: "How critique shapes design teams", url: "https://www.example.com/crit",
                              thought: " Silent sketching first? ")
        #expect(clip.slipText == """
        Silent sketching first?
        “In open critique, the first confident framing tends to become everyone’s framing.”
        — How critique shapes design teams · https://www.example.com/crit
        """)
        #expect(clip.host == "example.com")
        #expect(clip.origin.label == "Shared from example.com")
    }

    @Test func handlesMissingParts() {
        #expect(SharedClip().slipText == "")
        #expect(SharedClip(quote: "just text").slipText == "“just text”")
        #expect(SharedClip(url: "https://a.org").slipText == "— https://a.org")
        #expect(SharedClip(quote: "q").origin.label == "Shared")
    }
}
