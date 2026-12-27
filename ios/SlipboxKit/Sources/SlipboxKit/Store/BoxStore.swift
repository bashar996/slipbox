import Foundation
import Observation
import SlipboxCore
import SlipboxShared
import WidgetKit

/// The one slip-box document in memory (handover section 10). Every change goes through a named
/// method here or in a feature's `BoxStore` extension, built on `update(_:)`. Views read derived
/// values and call these methods; no view edits the box directly.
///
/// Saving: after every change, debounced by about 300 ms, and immediately when the app moves to the
/// background (`flush()`).
@MainActor
@Observable
public final class BoxStore {
    enum SaveState: Equatable { case saved, saving, failed }

    private(set) var box: Box
    private(set) var saveState: SaveState = .saved
    /// The toast on screen, if any. One at a time; a new one replaces it.
    private(set) var toast: Toast?

    @ObservationIgnored private let persistence: BoxPersistence
    @ObservationIgnored let clock: Clock
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    /// Called after every change to the box, so sync can send it out.
    @ObservationIgnored var onChange: ((Box) -> Void)?
    /// Bumped when a synced box arrives, with the notes it renamed (from, to), so the open note can follow.
    private(set) var syncRevision = 0
    @ObservationIgnored private(set) var lastRenamed: [(from: String, to: String)] = []
    @ObservationIgnored private var lastWidgetSnapshot: WidgetSnapshot?

    init(persistence: BoxPersistence = FileBoxPersistence.standard(), clock: @escaping Clock = systemClock) {
        self.persistence = persistence
        self.clock = clock
        // First launch starts with an empty box and the welcome steps. A file that can't be read is
        // left untouched on disk and the app starts empty rather than overwriting it.
        let loaded = try? persistence.load(now: clock())
        self.box = loaded ?? .empty
    }

    var now: Millis { clock() }

    // MARK: Changing the box

    /// Applies a change and schedules a save. The building block for every named mutation.
    @discardableResult
    func update<T>(_ change: (inout Box) -> T) -> T {
        let result = change(&box)
        scheduleSave()
        onChange?(box)
        return result
    }

    /// Replaces the whole box (import, delete all, sample box) and saves at once.
    func replace(with newBox: Box) {
        box = newBox
        flush()
        onChange?(box)
    }

    /// A box changed on another device. Saves it; any local renames go back out through `onChange`.
    func applySynced(_ newBox: Box, renamed: [(String, String)]) {
        box = newBox
        scheduleSave()
        lastRenamed = renamed.map { (from: $0.0, to: $0.1) }
        syncRevision += 1
        onChange?(box)
        for (from, to) in renamed { showToast("Two devices filed \(from) at once. This one's note is now \(to).") }
    }

    // MARK: Saving

    private func scheduleSave() {
        saveState = .saving
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.writeNow()
        }
    }

    /// Writes immediately. Called when the app moves to the background.
    func flush() {
        saveTask?.cancel()
        saveTask = nil
        writeNow()
    }

    private func writeNow() {
        do {
            try persistence.save(box)
            saveState = .saved
        } catch {
            saveState = .failed
        }
        refreshWidgets()
    }

    /// Writes what the widgets show and asks them to redraw, only when it changed.
    private func refreshWidgets() {
        guard SharedContainer.isAvailable else { return }
        var snapshot = box.widgetSnapshot(now: now)
        let changed = snapshot.inbox != lastWidgetSnapshot?.inbox || snapshot.stale != lastWidgetSnapshot?.stale
            || snapshot.revisit != lastWidgetSnapshot?.revisit
        guard changed else { return }
        snapshot.written = now
        lastWidgetSnapshot = snapshot
        SharedContainer.writeSnapshot(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Toasts

    struct Toast: Identifiable {
        let id = UUID()
        var message: LocalizedStringResource
        var actionLabel: LocalizedStringResource?
        var action: (@MainActor () -> Void)?
    }

    /// Shows a toast for about five seconds, replacing any toast already showing.
    func showToast(_ message: LocalizedStringResource, action label: LocalizedStringResource? = nil, perform action: (@MainActor () -> Void)? = nil) {
        let toast = Toast(message: message, actionLabel: label, action: action)
        self.toast = toast
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5.2))
            guard !Task.isCancelled, self?.toast?.id == toast.id else { return }
            self?.toast = nil
        }
    }

    func dismissToast() {
        toastTask?.cancel()
        toast = nil
    }

    /// Runs the toast's action and dismisses it.
    func runToastAction() {
        let action = toast?.action
        dismissToast()
        action?()
    }

    // MARK: Derived values

    var liveNotes: [Note] { box.liveNotes }
    var liveById: [String: Note] { box.liveById }
    var review: Review { buildReview(box.liveNotes, index: box.index) }

    func note(_ id: String?) -> Note? {
        guard let id else { return nil }
        return box.notes.first { $0.id == id && $0.isLive }
    }

    func source(_ id: String) -> Source? { box.sources.first { $0.id == id } }

    func slip(_ id: String) -> Fleeting? { box.fleeting.first { $0.id == id } }
}

// MARK: Named mutations shared by several screens

extension BoxStore {
    /// Saves a thought to the top of the inbox. Returns false when the text was empty.
    @discardableResult
    func capture(_ text: String, dictated: Bool) -> Bool {
        let saved = update { $0.capture(text, dictated: dictated, now: now) } != nil
        if saved { showToast("Saved to inbox. Process it within a day or two.") }
        return saved
    }

    /// Marks a note as opened.
    func visit(_ id: String) { update { $0.visit(id, now: now) } }

    /// Creates a note (the next free ID if `id` is taken) and returns the ID used.
    @discardableResult
    func createNote(_ id: String, prompt: String? = nil) -> String {
        update { $0.createNote(id, prompt: prompt, now: now) }
    }

    /// Removes an untouched new note when the user navigates away from it.
    func removeIfEmpty(_ id: String) { update { $0.removeIfEmpty(id) } }

    func editNote(_ id: String, _ change: (inout Note) -> Void) { update { $0.editNote(id, now: now, change) } }

    func finishEditing(_ id: String) { update { $0.finishEditing(id, now: now) } }

    func addLink(from: String, to: String) { update { $0.addLink(from: from, to: to, now: now) } }

    func setReason(from: String, to: String, reason: String) { update { $0.setReason(from: from, to: to, reason: reason, now: now) } }

    func setLinkType(from: String, to: String, type: LinkType?) { update { $0.setLinkType(from: from, to: to, type: type, now: now) } }

    func removeLink(from: String, to: String) { update { $0.removeLink(from: from, to: to, now: now) } }

    func pin(_ noteId: String, to term: String) { update { $0.pin(noteId, to: term) } }

    func unpin(_ noteId: String, from term: String) { update { $0.unpin(noteId, from: term) } }

    func addNote(_ noteId: String, toProject projectId: String) {
        update { box in
            box.editProject(projectId) { p in
                if !p.items.contains(.note(id: noteId)) { p.items.append(.note(id: noteId)) }
            }
        }
    }
}
