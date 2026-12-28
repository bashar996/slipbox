import Foundation
import SlipboxCore

// Projects' changes to the box (handover section 5, Projects). Reference: vMisc (projects) in the prototype.

extension BoxStore {
    func project(_ id: String?) -> Project? {
        guard let id else { return nil }
        return box.projects.first { $0.id == id }
    }

    /// Starts a project as an Essay with no items. The ID is `p` plus the time, as in the prototype.
    /// Returns nil when the title is empty.
    @discardableResult
    func createProject(title: String) -> String? {
        let t = jsTrim(title)
        guard !t.isEmpty else { return nil }
        let id = "p\(now)"
        update { $0.projects.append(Project(id: id, kind: "Essay", title: t, items: [])) }
        return id
    }

    /// The working title is one line: newlines become spaces.
    func setProjectTitle(_ id: String, _ title: String) {
        update { $0.editProject(id) { $0.title = title.replacingOccurrences(of: "\n", with: " ") } }
    }

    func setProjectKind(_ id: String, _ kind: String) {
        update { $0.editProject(id) { $0.kind = kind } }
    }

    func setBridgeText(in id: String, at item: Int, _ text: String) {
        update { box in
            box.editProject(id) { p in
                guard p.items.indices.contains(item), case .bridge = p.items[item] else { return }
                p.items[item] = .bridge(text: text)
            }
        }
    }

    /// Removes a note, bridge or deleted-note placeholder from the draft.
    func removeProjectItem(in id: String, at item: Int) {
        update { box in box.editProject(id) { p in if p.items.indices.contains(item) { p.items.remove(at: item) } } }
    }

    /// Move up (-1) or down (+1): swaps with the neighbouring item.
    func moveProjectItem(in id: String, at item: Int, by offset: Int) {
        update { $0.moveItem(in: id, from: item, by: offset) }
    }

    /// Drag to reorder, in item positions.
    func moveProjectItems(in id: String, fromOffsets: IndexSet, toOffset: Int) {
        update { $0.editProject(id) { $0.items.move(fromOffsets: fromOffsets, toOffset: toOffset) } }
    }

    /// "Write a bridge" on a gap row: an empty bridge at that spot.
    func insertBridge(in id: String, at position: Int) {
        update { $0.insertBridge(in: id, at: position) }
    }

    /// "+ Bridge": an empty bridge at the end.
    func appendBridge(in id: String) {
        update { $0.editProject(id) { $0.items.append(.bridge(text: "")) } }
    }

    /// Deletes the draft and its bridges. The notes stay.
    func deleteProject(_ id: String) {
        update { $0.projects.removeAll { $0.id == id } }
    }
}
