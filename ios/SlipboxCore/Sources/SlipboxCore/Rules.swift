// The method's rules (handover section 5): the five checks on a note, processing a slip,
// literature notes, sources and the index. Reference: vNote, vInbox, vLit and vMisc in the prototype.
// Messages are returned as values with the prototype's English wording; the app maps them to the String Catalog.

import Foundation

// MARK: The five checks on a note

public struct NoteCheck: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case ownWords, oneIdea, linked, everyLinkSaysWhy, reachable }
    public var kind: Kind
    public var done: Bool
    /// Only ownWords and oneIdea are ticked by the user; the rest are computed.
    public var userToggles: Bool { kind == .ownWords || kind == .oneIdea }
    /// For everyLinkSaysWhy: how many live links lack a reason.
    public var missingReasons: Int

    public var label: String {
        switch kind {
        case .ownWords: return "Written in your own words"
        case .oneIdea: return "One idea only"
        case .linked: return "Linked to at least one note"
        case .everyLinkSaysWhy: return "Every link says why"
        case .reachable: return "Reachable from the index"
        }
    }
    /// The hint shown while the check is not met.
    public var hint: String {
        switch kind {
        case .ownWords: return "Tick when it isn't a paraphrase of the source"
        case .oneIdea: return "If you wrote \"and also\", split it"
        case .linked: return "Add a link in the side panel"
        case .everyLinkSaysWhy: return missingReasons > 0 ? "\(missingReasons) link\(missingReasons > 1 ? "s" : "") without a reason" : "Add a link first"
        case .reachable: return "Add it, or a note above it, to an index entry"
        }
    }
}

/// The five checks, in order. `liveById` holds the live notes.
public func noteChecks(_ n: Note, liveById: [String: Note], index: [IndexEntry]) -> [NoteCheck] {
    let real = n.links.filter { liveById[$0.to] != nil }.count
    let missing = n.links.filter { liveById[$0.to] != nil && jsTrim($0.reason).isEmpty }.count
    return [
        NoteCheck(kind: .ownWords, done: n.ownWords, missingReasons: 0),
        NoteCheck(kind: .oneIdea, done: n.oneIdea, missingReasons: 0),
        NoteCheck(kind: .linked, done: real > 0, missingReasons: 0),
        NoteCheck(kind: .everyLinkSaysWhy, done: real > 0 && missing == 0, missingReasons: missing),
        NoteCheck(kind: .reachable, done: reachable(n.id, index: index), missingReasons: 0)
    ]
}

/// What the coaching level shows under a note: strong = checklist and prompt, light = checklist, off = neither.
public func coachingShows(_ level: CoachingLevel) -> (checklist: Bool, prompt: Bool) {
    switch level { case .strong: return (true, true); case .light: return (true, false); case .off: return (false, false) }
}

// MARK: Processing a slip into a permanent note

/// The draft of a slip being processed. It must survive leaving the tab, a posture change and backgrounding.
public struct ProcessDraft: Codable, Equatable, Sendable {
    public var fid: String
    public var title: String = ""
    public var body: String = ""
    /// The note it follows; "" for a new line of thought; nil while not chosen.
    public var parent: String?
    public var links: [Link] = []
    /// The placement filter.
    public var q: String = ""
    /// A source pre-filled by "Develop" on a literature note.
    public var source: String = ""
    public init(fid: String, source: String = "") { self.fid = fid; self.source = source }
}

public enum ProcessStatus: Equatable, Sendable {
    case rephrase, needClaim, needExplanation, needPlacement, needLink, readyButReasonMissing, ready
    public var english: String {
        switch self {
        case .rephrase: return "Rephrase before filing."
        case .needClaim: return "Start with a one-line claim."
        case .needExplanation: return "Explain it in a few sentences."
        case .needPlacement: return "Choose where it goes in the sequence."
        case .needLink: return "Link it to at least one note."
        case .readyButReasonMissing: return "Ready, though a link without a reason is easy to forget."
        case .ready: return "Ready to file."
        }
    }
}

public struct PlacementCandidate: Equatable, Sendable {
    /// The note to continue from, or "" for "Start a new line of thought" (or "Your first note" in an empty box).
    public var parent: String
    /// The ID the new note would get.
    public var becomes: String
    public var isNewLine: Bool { parent.isEmpty }
}

public struct ProcessEvaluation: Equatable, Sendable {
    /// Step 1: a title, and a body longer than 20 characters.
    public var step1Done: Bool
    /// Step 2: a place in the sequence is chosen.
    public var step2Done: Bool
    /// Whether step 3 applies: the box already has live notes.
    public var needsLinks: Bool
    /// Step 3: at least one link, or none needed.
    public var step3Done: Bool
    /// The text repeats the slip.
    public var copied: Bool
    public var canFile: Bool
    public var status: ProcessStatus
    /// The ID the note will get, or nil until a place is chosen.
    public var newId: String?
    public var candidates: [PlacementCandidate]
}

/// Evaluates a processing draft against the box, as vInbox does.
public func evaluateProcess(_ draft: ProcessDraft, slip: Fleeting, box: Box) -> ProcessEvaluation {
    let live = box.liveNotes
    let q = fold(jsTrim(draft.q))
    let pool = live.filter { q.isEmpty || $0.id.hasPrefix(q) || fold($0.title).contains(q) || fold($0.body).contains(q) }
    var candidates = pool.prefix(q.isEmpty ? 8 : 9).map { PlacementCandidate(parent: $0.id, becomes: nextChild($0.id, box.notes)) }
    candidates.append(PlacementCandidate(parent: "", becomes: nextChild("", box.notes)))

    let step1 = !jsTrim(draft.title).isEmpty && jsLength(jsTrim(draft.body)) > 20
    let step2 = draft.parent != nil
    let needsLinks = !live.isEmpty
    let step3 = !needsLinks || !draft.links.isEmpty
    let slipText = jsTrim(stripLiteraturePrefix(fold(slip.text)))
    let copied = jsLength(slipText) > 12 && (fold(draft.body).contains(slipText) || jsTrim(fold(draft.title)) == slipText)

    let status: ProcessStatus =
        copied ? .rephrase :
        jsTrim(draft.title).isEmpty ? .needClaim :
        !step1 ? .needExplanation :
        !step2 ? .needPlacement :
        !step3 ? .needLink :
        draft.links.contains(where: { jsTrim($0.reason).isEmpty }) ? .readyButReasonMissing : .ready
    return ProcessEvaluation(step1Done: step1, step2Done: step2, needsLinks: needsLinks, step3Done: step3, copied: copied,
                             canFile: step1 && step2 && step3 && !copied, status: status,
                             newId: draft.parent.map { nextChild($0, box.notes) }, candidates: candidates)
}

/// Removes a leading "from l-12:" (already folded) from a slip made by "Develop".
private func stripLiteraturePrefix(_ folded: String) -> String {
    let re = try! NSRegularExpression(pattern: "^from l-\\d+:\\s*")
    let ns = folded as NSString
    guard let m = re.firstMatch(in: folded, range: NSRange(location: 0, length: ns.length)) else { return folded }
    return ns.substring(from: m.range.length)
}

// MARK: Literature notes

public enum LitWarning: Equatable, Sendable {
    case tooLong, looksLikeQuote, noPage
    public var english: String {
        switch self {
        case .tooLong: return "Too long for a literature note. Keep only what you'll need, in your words."
        case .looksLikeQuote: return "Looks like a quote. Rephrase it, or keep the quote short and note the page."
        case .noPage: return "Add the page so you can find it again."
        }
    }
}

public struct LitDraftEvaluation: Equatable, Sendable {
    /// Trimmed length, for the "n / 280" counter (accent above 280).
    public var length: Int
    public var canSave: Bool
    /// First match wins: too long, a quote, no page.
    public var warning: LitWarning?
    public var counterIsAccent: Bool { length > 280 }
}

private let quoteStart = try! NSRegularExpression(pattern: "^\\s*[\"“'‘«„]")
private let quotedRun = try! NSRegularExpression(pattern: "[\"“«„][^\"”»]{40,}[\"”»]?")

public func evaluateLitDraft(source: String, text: String, page: String) -> LitDraftEvaluation {
    let len = jsLength(jsTrim(text))
    let range = NSRange(location: 0, length: (text as NSString).length)
    let quote = quoteStart.firstMatch(in: text, range: range) != nil || quotedRun.firstMatch(in: text, range: range) != nil
    let warning: LitWarning? = len > 280 ? .tooLong : quote ? .looksLikeQuote : (len > 0 && !source.isEmpty && jsTrim(page).isEmpty) ? .noPage : nil
    return LitDraftEvaluation(length: len, canSave: !source.isEmpty && len > 0 && len <= 600, warning: warning)
}

/// The next literature note ID: `L-` plus one more than the largest number in use.
public func nextLitId(_ lit: [LitNote]) -> String {
    let maxN = lit.reduce(0) { m, l in max(m, Int(l.id.filter(\.isASCII).filter(\.isNumber)) ?? 0) }
    return "L-\(maxN + 1)"
}

// MARK: Sources

public enum SourceError: Equatable, Sendable {
    case needsTitle, badYear, duplicate, badLink
    public var english: String {
        switch self {
        case .badLink: return "That doesn't look like a web address."
        case .needsTitle: return "A source needs a title."
        case .badYear: return "Year should be a number, like 2017."
        case .duplicate: return "That source is already in your list."
        }
    }
}

/// Validates the add-source form. On success returns the source to add (empty author becomes "Unknown").
public func validateNewSource(title: String, author: String, year: String, kind: String, url: String = "", existing: [Source], id: String) -> Result<Source, SourceErrorBox> {
    let t = jsTrim(title)
    if t.isEmpty { return .failure(SourceErrorBox(.needsTitle)) }
    let y = jsTrim(digits(year))   // typed Arabic-Indic digits are accepted (handover section 9)
    if !y.isEmpty && !(y.count >= 3 && y.count <= 4 && y.allSatisfy { $0.isASCII && $0.isNumber }) { return .failure(SourceErrorBox(.badYear)) }
    let a = jsTrim(author).isEmpty ? "Unknown" : jsTrim(author)
    if existing.contains(where: { $0.title.lowercased() == t.lowercased() && $0.author.lowercased() == a.lowercased() }) { return .failure(SourceErrorBox(.duplicate)) }
    guard case .success(let link) = normalizeSourceLink(url) else { return .failure(SourceErrorBox(.badLink)) }
    return .success(Source(id: id, author: a, year: y, title: t, kind: kind, url: link))
}

/// Turns what was typed in a source's Link field into the address to save. Empty means no link (nil).
/// A missing scheme gets https://; a DOI ("10.1000/xyz" or "doi:10.1000/xyz") becomes a doi.org link.
/// Only http and https addresses with a dotted host are accepted. Same rules as the desktop's
/// normalizeLink in desktop/src/core.js.
public func normalizeSourceLink(_ raw: String) -> Result<String?, SourceErrorBox> {
    var s = jsTrim(raw)
    if s.isEmpty { return .success(nil) }
    if s.range(of: #"^(doi:\s*)?10\.\d{4,9}/\S+$"#, options: [.regularExpression, .caseInsensitive]) != nil {
        s = "https://doi.org/" + s.replacingOccurrences(of: #"^doi:\s*"#, with: "", options: [.regularExpression, .caseInsensitive])
    } else if s.range(of: #"^[A-Za-z][A-Za-z0-9+.-]*:(?!\d)"#, options: .regularExpression) == nil {
        s = "https://" + s
    }
    let ok = s.range(of: #"^https?://[^\s/?#@]+\.[^\s/?#@.]+(?::\d+)?([/?#]\S*)?$"#, options: [.regularExpression, .caseInsensitive]) != nil
    return ok ? .success(s) : .failure(SourceErrorBox(.badLink))
}

/// The part of a source link shown on screen: the host without "www.".
public func sourceLinkLabel(_ url: String) -> String {
    guard let host = URL(string: url)?.host() else { return url }
    return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
}

/// Wraps SourceError so it can be a Result failure.
public struct SourceErrorBox: Error, Equatable, Sendable { public let error: SourceError; public init(_ e: SourceError) { error = e } }

// MARK: Index

/// "More than four notes here. Point to one entry note and let it link the rest."
public func indexEntryHasTooMany(_ entry: IndexEntry, liveById: [String: Note]) -> Bool { entry.ids.filter { liveById[$0] != nil }.count > 4 }

/// A new term is rejected if its folded form already exists. Returns the error text, or nil when it can be added.
public func indexTermError(_ term: String, existing: [IndexEntry]) -> String? {
    let t = jsTrim(term)
    if t.isEmpty { return nil }
    return existing.contains { fold($0.term) == fold(t) } ? "\"\(t)\" is already an entry." : nil
}
