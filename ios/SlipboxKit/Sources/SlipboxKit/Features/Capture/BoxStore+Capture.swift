import Foundation
import SlipboxCore
import SlipboxShared

extension BoxStore {
    /// Saves a slip from outside the Capture tab, with where it came from. Returns the slip, or nil when empty.
    @discardableResult
    public func capture(_ text: String, origin: CaptureOrigin, toast: Bool = true) -> Fleeting? {
        let slip = update { $0.capture(text, origin: origin, now: now) }
        if slip != nil, toast { showToast("Saved to inbox. Process it within a day or two.") }
        return slip
    }

    /// Removes a slip without the Undo toast (Siri's Undo).
    public func removeSlip(_ id: String) {
        guard box.fleeting.contains(where: { $0.id == id }) else { return }
        update { _ = $0.discardSlip(id) }
    }

    /// Moves slips saved by extensions, Siri or Shortcuts while the app wasn't running into the inbox.
    func drainCaptureQueue() {
        guard let queue = SharedContainer.queue(inApp: true), !queue.pending().isEmpty else { return }
        let added = update { queue.drain(into: &$0) }
        guard !added.isEmpty else { return }
        showToast("\(added.count) slips added to the inbox.")
    }
}
