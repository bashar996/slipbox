import Foundation
import Testing
import SlipboxCore
@testable import SlipboxKit

/// M3, store half: changes reach the file and survive a new store (a force quit), and a deleted note's
/// ID stays reserved after a save and reload.
@MainActor
@Suite("M3 · Store and saving")
struct BoxStoreTests {
    let clock: Clock = { 1_790_000_000_000 }

    private func tempFile() -> FileBoxPersistence {
        FileBoxPersistence(url: FileManager.default.temporaryDirectory.appending(path: "slipbox-test-\(UUID().uuidString).json"))
    }

    @Test func changesSurviveAReload() {
        let file = tempFile()
        let store = BoxStore(persistence: file, clock: clock)
        store.replace(with: Box.sample(now: clock()))
        store.capture("silent sketching before critique", dictated: false)
        store.flush()

        let reopened = BoxStore(persistence: file, clock: clock)
        #expect(reopened.box == store.box)
        #expect(reopened.box.fleeting.first?.text == "silent sketching before critique")
    }

    @Test func deletedIdStaysReservedAfterReload() {
        let file = tempFile()
        let store = BoxStore(persistence: file, clock: clock)
        store.replace(with: Box.sample(now: clock()))
        store.update { _ = $0.delete("2a2", now: clock()) }
        store.flush()

        let reopened = BoxStore(persistence: file, clock: clock)
        #expect(reopened.note("2a2") == nil)
        #expect(nextChild("2a", reopened.box.notes) == "2a3")
    }

    @Test func firstLaunchIsEmpty() {
        let store = BoxStore(persistence: tempFile(), clock: clock)
        #expect(store.box == .empty)
    }

    @Test func debouncedSaveMarksSaving() async throws {
        let store = BoxStore(persistence: tempFile(), clock: clock)
        store.capture("a thought", dictated: false)
        #expect(store.saveState == .saving)
        try await Task.sleep(for: .milliseconds(500))
        #expect(store.saveState == .saved)
    }
}
