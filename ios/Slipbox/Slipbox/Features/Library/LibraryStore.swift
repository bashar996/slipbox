import Foundation
import SlipboxCore

// Library's changes to the box: literature notes, sources and the index (handover section 5).
// Reference: vLit (save, develop) and vMisc (sources, index) in the prototype.

extension BoxStore {
    // MARK: Literature notes

    /// Saves the literature note being composed, when `evaluateLitDraft` allows it. Returns its ID.
    @discardableResult
    func saveLitNote(source: String, text: String, page: String) -> String? {
        let id = update { $0.saveLitNote(source: source, text: text, page: page) }
        if id != nil { showToast("Literature note saved.") }
        return id
    }

    /// "Develop": puts a slip "From L-21: text" at the top of the inbox and returns its processing draft,
    /// with the source pre-filled.
    func developLitNote(_ litId: String) -> ProcessDraft? {
        update { $0.develop(litId, now: now) }
    }

    // MARK: Sources

    /// Adds a source from the form. Returns the reason it was refused, or nil when it was added.
    /// New sources get the ID `s` plus the time, as the prototype gives them.
    func addSource(title: String, author: String, year: String, kind: String, link: String = "") -> SourceError? {
        switch validateNewSource(title: title, author: author, year: year, kind: kind, url: link, existing: box.sources, id: "s\(now)") {
        case .failure(let e):
            return e.error
        case .success(let source):
            update { $0.sources.append(source) }
            showToast("Source added. Take literature notes as you read it.")
            return nil
        }
    }

    /// Removes a source, its literature notes, and the citation on notes that used it.
    func removeSource(_ id: String) { update { $0.removeSource(id) } }

    /// Sets a source's link, or removes it when `link` is empty. Returns the reason it was refused.
    func setSourceLink(_ id: String, _ link: String) -> SourceError? {
        if case .failure(let e) = normalizeSourceLink(link) { return e.error }
        update { $0.setSourceLink(id, link) }
        return nil
    }

    // MARK: Index

    /// Adds an index term. Returns false when its folded form is already an entry.
    @discardableResult
    func addIndexTerm(_ term: String) -> Bool {
        update { $0.addIndexTerm(term) } == nil
    }

    /// Removes an entry point. The notes stay.
    func removeIndexEntry(_ term: String) { update { $0.index.removeAll { $0.term == term } } }
}
