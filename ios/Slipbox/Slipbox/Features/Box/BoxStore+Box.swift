import Foundation
import SlipboxCore

// Named changes made from the Box tab: editing a note's fields, the two user checks, split and delete.

extension BoxStore {
    /// The title is one line: a typed return becomes a space, as in the prototype.
    func setTitle(_ id: String, _ title: String) {
        editNote(id) { $0.title = title.replacingOccurrences(of: "\n", with: " ") }
    }

    func setBody(_ id: String, _ body: String) { editNote(id) { $0.body = body } }

    func setSource(_ id: String, _ source: String) { editNote(id) { $0.source = source } }

    func setPage(_ id: String, _ page: String) { editNote(id) { $0.page = page } }

    func setOwnWords(_ id: String, _ on: Bool) { editNote(id) { $0.ownWords = on } }

    func setOneIdea(_ id: String, _ on: Bool) { editNote(id) { $0.oneIdea = on } }

    /// Deletes a note, keeping its ID reserved. Returns the note to open next.
    func deleteNote(_ id: String) -> String? { update { $0.delete(id, now: now) } }

    func undeleteNote(_ id: String) { update { $0.undelete(id) } }

    /// Splits a note and returns the new note's ID, or nil when the title or moved text is empty.
    func splitNote(_ id: String, stays: String, newTitle: String, moves: String) -> String? {
        update { $0.split(id, stays: stays, newTitle: newTitle, moves: moves, now: now) }
    }
}
