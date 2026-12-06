import Foundation
import SlipboxCore

// Processing a slip (handover section 5, "Processing a slip into a permanent note").

extension BoxStore {
    /// Files the slip being processed as a permanent note and removes the slip. Returns the new note's
    /// ID, or nil when the draft is not ready or the slip is gone.
    func fileSlip(_ draft: ProcessDraft) -> String? {
        guard let slip = slip(draft.fid), evaluateProcess(draft, slip: slip, box: box).canFile else { return nil }
        if case .success(let id) = update({ $0.file(draft, now: now) }) { return id }
        return nil
    }

    /// Removes a slip as not useful. Returns it with its position, for Undo.
    func discardSlip(_ fid: String) -> (slip: Fleeting, position: Int)? {
        guard slip(fid) != nil else { return nil }
        return update { $0.discardSlip(fid) }
    }

    /// Undo for discard: puts the slip back where it was.
    func restoreSlip(_ slip: Fleeting, at position: Int) {
        update { $0.restoreSlip(slip, at: position) }
    }
}
