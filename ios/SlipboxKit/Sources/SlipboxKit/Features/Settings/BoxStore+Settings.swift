import Foundation
import SlipboxCore

/// Whole-box changes made from Settings and data (handover section 10).
extension BoxStore {
    /// Replaces the box with an imported backup that has already been validated.
    func importBox(_ imported: Box) {
        replace(with: imported)
    }

    /// "Delete all notes": leaves an empty box.
    func deleteAll() {
        replace(with: .empty)
    }

    #if DEBUG
    /// "Load sample box", in debug builds only.
    func loadSample() {
        replace(with: Box.sample(now: now))
    }
    #endif
}
