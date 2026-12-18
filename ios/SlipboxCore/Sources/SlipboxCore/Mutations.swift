// Every change to a box, as named, pure mutating methods (handover sections 5 and 10).
// BoxStore calls these and handles saving, undo and toasts; no view edits the box directly.
// Reference: saveCap, vInbox (file, discard), finishEdit, create, openSplit/doSplit, askDelete/doDelete,
// vLit (save, develop) and vMisc (sources, index, projects) in the prototype.

import Foundation

extension Box {
    // MARK: Capture

    /// Saves a fleeting slip to the top of the inbox. Trims the text; empty text saves nothing (returns nil).
    /// Origin is "Mobile", or "Mobile · voice" when any of it was dictated.
    @discardableResult
    public mutating func capture(_ text: String, dictated: Bool, now: Millis) -> Fleeting? {
        let t = jsTrim(text)
        guard !t.isEmpty else { return nil }
        let slip = Fleeting(id: "f\(now)", text: t, origin: dictated ? "Mobile · voice" : "Mobile", ts: now)
        fleeting.insert(slip, at: 0)
        return slip
    }

    // MARK: Processing

    public enum FileError: Error, Equatable, Sendable { case slipMissing, notReady(ProcessStatus) }

    /// Files a processed slip as a permanent note and removes the slip. Returns the new note's ID.
    public mutating func file(_ draft: ProcessDraft, now: Millis) -> Result<String, FileError> {
        guard let slip = fleeting.first(where: { $0.id == draft.fid }) else { return .failure(.slipMissing) }
        let ev = evaluateProcess(draft, slip: slip, box: self)
        guard ev.canFile, let id = ev.newId else { return .failure(.notReady(ev.status)) }
        notes.append(Note(id: id, title: jsTrim(draft.title), body: jsTrim(draft.body), source: draft.source, links: draft.links,
                          ownWords: true, oneIdea: false, created: now, edited: now, visited: now))
        fleeting.removeAll { $0.id == draft.fid }
        return .success(id)
    }

    /// Removes a slip. Returns it with its position, for Undo.
    public mutating func discardSlip(_ fid: String) -> (slip: Fleeting, position: Int)? {
        guard let i = fleeting.firstIndex(where: { $0.id == fid }) else { return nil }
        return (fleeting.remove(at: i), i)
    }

    /// Undo for discard: puts the slip back at the same position.
    public mutating func restoreSlip(_ slip: Fleeting, at position: Int) { fleeting.insert(slip, at: min(position, fleeting.count)) }

    // MARK: Notes

    /// Creates a note at `id` (the next child, if taken), e.g. "Continue the thought" or answering a prompt.
    /// Returns the ID actually used.
    @discardableResult
    public mutating func createNote(_ id: String, prompt: String? = nil, now: Millis) -> String {
        let use = notes.contains { $0.id == id } ? nextChild(parentOf(id), notes) : id
        notes.append(Note(id: use, created: now, edited: now, visited: now, prompt: prompt))
        return use
    }

    /// A note with no title, body or links is removed outright when the user navigates away from it.
    /// Returns true when it was removed.
    @discardableResult
    public mutating func removeIfEmpty(_ id: String) -> Bool {
        guard let n = notes.first(where: { $0.id == id }), n.isLive, jsTrim(n.title).isEmpty, jsTrim(n.body).isEmpty, n.links.isEmpty else { return false }
        notes.removeAll { $0.id == id }
        return true
    }

    /// Changes a note and stamps `edited`.
    public mutating func editNote(_ id: String, now: Millis, _ change: (inout Note) -> Void) {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { return }
        change(&notes[i]); notes[i].edited = now
    }

    /// Marks a note as opened (for "Worth another look" and Recent).
    public mutating func visit(_ id: String, now: Millis) {
        if let i = notes.firstIndex(where: { $0.id == id }) { notes[i].visited = now }
    }

    /// When editing ends: every [[id]] naming another live note that isn't linked yet becomes a link with no reason;
    /// the title is trimmed and the prompt removed.
    public mutating func finishEditing(_ id: String, now: Millis) {
        let live = Set(notes.filter(\.isLive).map(\.id))
        editNote(id, now: now) { n in
            for t in inlineLinkIds(n.body) where t != n.id && live.contains(t) && !n.links.contains(where: { $0.to == t }) {
                n.links.append(Link(to: t))
            }
            n.prompt = nil
            n.title = jsTrim(n.title)
        }
    }

    /// Adds a link, unless it points to itself or already exists.
    public mutating func addLink(from: String, to: String, now: Millis) {
        guard from != to else { return }
        editNote(from, now: now) { n in if !n.links.contains(where: { $0.to == to }) { n.links.append(Link(to: to)) } }
    }

    public mutating func setReason(from: String, to: String, reason: String, now: Millis) {
        editNote(from, now: now) { n in if let i = n.links.firstIndex(where: { $0.to == to }) { n.links[i].reason = reason } }
    }

    /// Sets or clears a link's type. Nil makes it untyped again.
    public mutating func setLinkType(from: String, to: String, type: LinkType?, now: Millis) {
        editNote(from, now: now) { n in if let i = n.links.firstIndex(where: { $0.to == to }) { n.links[i].type = type } }
    }

    public mutating func removeLink(from: String, to: String, now: Millis) {
        editNote(from, now: now) { n in n.links.removeAll { $0.to == to } }
    }

    // MARK: Split

    /// The split sheet's starting text: every paragraph but the last stays, the last moves out.
    public func splitDraft(_ id: String) -> (stays: String, moves: String, newId: String)? {
        guard let n = notes.first(where: { $0.id == id }) else { return nil }
        let ps = paragraphs(n.body)
        let stays = ps.count > 1 ? ps.dropLast().joined(separator: "\n\n") : n.body
        let moves = ps.count > 1 ? ps.last! : ""
        return (stays, moves, nextChild(id, notes))
    }

    /// Splits a note: the new note is the next child, copies source, page and ownWords, has oneIdea,
    /// and links back with "Split from <id>.". The original also gets oneIdea. Returns the new ID, or nil
    /// when the title or the moved text is empty.
    public mutating func split(_ id: String, stays: String, newTitle: String, moves: String, now: Millis) -> String? {
        guard !jsTrim(moves).isEmpty, !jsTrim(newTitle).isEmpty, let i = notes.firstIndex(where: { $0.id == id }) else { return nil }
        notes[i].body = jsTrim(stays); notes[i].oneIdea = true; notes[i].edited = now
        let o = notes[i], newId = nextChild(id, notes)
        notes.append(Note(id: newId, title: jsTrim(newTitle), body: jsTrim(moves), source: o.source, page: o.page,
                          links: [Link(to: id, reason: "Split from \(id).")], ownWords: o.ownWords, oneIdea: true,
                          created: now, edited: now, visited: now))
        return newId
    }

    // MARK: Delete

    /// What deleting a note affects: live notes that follow it in the sequence, and live notes linking to it.
    public func deleteImpact(_ id: String) -> (follow: Int, linking: Int) {
        let live = liveNotes
        return (live.filter { parentOf($0.id) == id }.count, live.filter { $0.links.contains { $0.to == id } }.count)
    }

    /// The confirmation body, as the prototype words it.
    public func deleteMessageEnglish(_ id: String) -> String {
        let (kids, backs) = deleteImpact(id)
        var bits: [String] = []
        if kids > 0 { bits.append("\(kids) note\(kids > 1 ? "s follow" : " follows") it in the sequence") }
        if backs > 0 { bits.append("\(backs) note\(backs > 1 ? "s link" : " links") to it") }
        return (bits.isEmpty ? "" : bits.joined(separator: " and ") + ". ") + "The ID \(id) stays reserved so the sequence never shifts; links to it will show as deleted."
    }

    /// Deletes a note, keeping its ID reserved. Returns the note to open next: the parent if live, else the first live note.
    public mutating func delete(_ id: String, now: Millis) -> String? {
        if let i = notes.firstIndex(where: { $0.id == id }) { notes[i].deleted = true; notes[i].deletedAt = now }
        let live = liveNotes
        return (live.first { $0.id == parentOf(id) } ?? live.first)?.id
    }

    /// Undo for delete.
    public mutating func undelete(_ id: String) {
        if let i = notes.firstIndex(where: { $0.id == id }) { notes[i].deleted = nil; notes[i].deletedAt = nil }
    }

    /// How a link reads in Connections: its target, or "Deleted note" / "Missing note".
    public func linkTargetState(_ to: String) -> LinkTarget {
        guard let n = notes.first(where: { $0.id == to }) else { return .missing }
        return n.isLive ? .live : .deleted
    }
    public enum LinkTarget: Equatable, Sendable { case live, deleted, missing }

    // MARK: Literature notes and sources

    /// Saves a literature note when the draft allows it. Returns its ID.
    public mutating func saveLitNote(source: String, text: String, page: String) -> String? {
        guard evaluateLitDraft(source: source, text: text, page: page).canSave else { return nil }
        let id = nextLitId(lit)
        lit.append(LitNote(id: id, src: source, text: jsTrim(text), page: jsTrim(page)))
        return id
    }

    /// "Develop": a slip "From L-21: text" with origin Literature note, ready to process with the source pre-filled.
    public mutating func develop(_ litId: String, now: Millis) -> ProcessDraft? {
        guard let l = lit.first(where: { $0.id == litId }) else { return nil }
        let fid = "f\(now)"
        fleeting.insert(Fleeting(id: fid, text: "From \(l.id): \(l.text)", origin: "Literature note", ts: now), at: 0)
        return ProcessDraft(fid: fid, source: l.src)
    }

    /// What removing a source affects: its literature notes (deleted with it) and the live notes citing it.
    public func sourceImpact(_ id: String) -> (lit: Int, cited: Int) {
        (lit.filter { $0.src == id }.count, liveNotes.filter { $0.source == id }.count)
    }

    /// Removes a source, deletes its literature notes and clears the citation on notes that used it.
    public mutating func removeSource(_ id: String) {
        sources.removeAll { $0.id == id }
        lit.removeAll { $0.src == id }
        for i in notes.indices where notes[i].source == id { notes[i].source = ""; notes[i].page = "" }
    }

    /// Sets or clears (empty text) a source's link. Returns the error when the text isn't a web address.
    @discardableResult
    public mutating func setSourceLink(_ id: String, _ raw: String) -> SourceError? {
        switch normalizeSourceLink(raw) {
        case .failure(let e): return e.error
        case .success(let url):
            if let i = sources.firstIndex(where: { $0.id == id }) { sources[i].url = url }
            return nil
        }
    }

    // MARK: Index

    /// Adds a term (kept sorted), unless its folded form exists. Returns the error text when rejected.
    @discardableResult
    public mutating func addIndexTerm(_ term: String) -> String? {
        let t = jsTrim(term)
        guard !t.isEmpty else { return nil }
        if let err = indexTermError(t, existing: index) { return err }
        index.append(IndexEntry(term: t, ids: []))
        index.sort { $0.term.localizedCompare($1.term) == .orderedAscending }   // localeCompare
        return nil
    }

    public mutating func pin(_ noteId: String, to term: String) {
        if let i = index.firstIndex(where: { $0.term == term }), !index[i].ids.contains(noteId) { index[i].ids.append(noteId) }
    }
    public mutating func unpin(_ noteId: String, from term: String) {
        if let i = index.firstIndex(where: { $0.term == term }) { index[i].ids.removeAll { $0 == noteId } }
    }

    // MARK: Projects

    public mutating func editProject(_ id: String, _ change: (inout Project) -> Void) {
        if let i = projects.firstIndex(where: { $0.id == id }) { change(&projects[i]) }
    }
    /// "Add bridge" on a gap row: inserts an empty bridge at that spot.
    public mutating func insertBridge(in project: String, at position: Int) {
        editProject(project) { $0.items.insert(.bridge(text: ""), at: min(max(0, position), $0.items.count)) }
    }
    public mutating func moveItem(in project: String, from: Int, by offset: Int) {
        editProject(project) { p in
            let to = from + offset
            guard p.items.indices.contains(from), p.items.indices.contains(to) else { return }
            p.items.swapAt(from, to)
        }
    }

    // MARK: Whole box

    /// The Settings line: "16 notes · 7 in inbox · 8 sources · 8 literature notes" (prototype wording).
    public var statsEnglish: String { "\(liveNotes.count) notes · \(fleeting.count) in inbox · \(sources.count) sources · \(lit.count) literature notes" }
}
