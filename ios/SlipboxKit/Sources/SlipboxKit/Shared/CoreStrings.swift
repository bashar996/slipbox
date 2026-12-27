import Foundation
import SlipboxCore

// The core returns messages as values with the prototype's English wording. These map them to the
// String Catalog, so both languages read the same as the web app (handover section 9).
// Keys are the prototype's English; counts are Int interpolations so the catalog can vary by plural.

extension ProcessStatus {
    var localized: LocalizedStringResource {
        switch self {
        case .rephrase: "Rephrase before filing."
        case .needClaim: "Start with a one-line claim."
        case .needExplanation: "Explain it in a few sentences."
        case .needPlacement: "Choose where it goes in the sequence."
        case .needLink: "Link it to at least one note."
        case .readyButReasonMissing: "Ready, though a link without a reason is easy to forget."
        case .ready: "Ready to file."
        }
    }
}

extension LitWarning {
    var localized: LocalizedStringResource {
        switch self {
        case .tooLong: "Too long for a literature note. Keep only what you'll need, in your words."
        case .looksLikeQuote: "Looks like a quote. Rephrase it, or keep the quote short and note the page."
        case .noPage: "Add the page so you can find it again."
        }
    }
}

extension SourceError {
    var localized: LocalizedStringResource {
        switch self {
        case .needsTitle: "A source needs a title."
        case .badYear: "Year should be a number, like 2017."
        case .duplicate: "That source is already in your list."
        case .badLink: "That doesn't look like a web address."
        }
    }
}

extension ImportError {
    var localized: LocalizedStringResource {
        switch self {
        case .notJSON: "That file isn't valid JSON."
        case .noNotes: "That file doesn't look like a Slipbox export: no notes found."
        case .invalidId(let id): "Note ID \"\(id)\" isn't a valid Luhmann ID."
        case .duplicateId(let id): "Two notes share the ID \(id)."
        }
    }
}

extension NoteCheck {
    var localizedLabel: LocalizedStringResource {
        switch kind {
        case .ownWords: "Written in your own words"
        case .oneIdea: "One idea only"
        case .linked: "Linked to at least one note"
        case .everyLinkSaysWhy: "Every link says why"
        case .reachable: "Reachable from the index"
        }
    }

    var localizedHint: LocalizedStringResource {
        switch kind {
        case .ownWords: "Tick when it isn't a paraphrase of the source"
        case .oneIdea: "If you wrote \"and also\", split it"
        case .linked: "Add a link in the side panel"
        case .everyLinkSaysWhy: missingReasons > 0 ? "\(missingReasons) links without a reason" : "Add a link first"
        case .reachable: "Add it, or a note above it, to an index entry"
        }
    }
}

extension Ago {
    /// The compact wording of ago(), not the system's relative formatter, so both platforms read the same.
    var localized: LocalizedStringResource {
        switch self {
        case .justNow: "just now"
        case .minutes(let m): "\(m) min ago"
        case .hours(let h): "\(h) h ago"
        case .days(let d): "\(d) days ago"
        case .months(let m): "\(m) months ago"
        }
    }
}

/// The thinking prompts, localized. Same order as `thinkingPrompts` in the core.
let localizedThinkingPrompts: [LocalizedStringResource] = [
    "What would someone who disagrees with this say?",
    "What does this explain that you couldn't explain before?",
    "Which note you already have does this contradict?",
    "If this is true, what follows from it?",
    "Where else have you seen the same pattern?"
]

/// A slip's age in the inbox list: "today", "yesterday", "3 days", plus " · going stale" at four days.
func slipAgeText(_ slip: Fleeting, now: Millis) -> LocalizedStringResource {
    let (days, stale) = slipAge(slip, now: now)
    switch (days, stale) {
    case (..<1, _): return "today"
    case (1, _): return "yesterday"
    case (_, false): return "\(days) days"
    case (_, true): return "\(days) days · going stale"
    }
}

extension Outline {
    /// "6 notes · ~412 words · 1 gap to bridge". Built from one phrase per count so each gets its plural form.
    var localizedMeta: String {
        var parts = [String(localized: "\(noteCount) notes"), String(localized: "~\(words) words")]
        if gaps > 0 { parts.append(String(localized: "\(gaps) gaps to bridge")) }
        return parts.joined(separator: " · ")
    }
}

/// The delete confirmation, as the prototype words it: the counts that apply, joined, then the reserved-ID sentence.
func deleteMessage(id: String, follow: Int, linking: Int) -> String {
    var bits: [String] = []
    if follow > 0 { bits.append(String(localized: "\(follow) notes follow it in the sequence")) }
    if linking > 0 { bits.append(String(localized: "\(linking) notes link to it")) }
    let reserved = String(localized: "The ID \(id) stays reserved so the sequence never shifts; links to it will show as deleted.")
    guard !bits.isEmpty else { return reserved }
    return bits.joined(separator: String(localized: " and ")) + String(localized: ". ") + reserved
}

/// A source's kind ("Book", "Paper"…) and a project's kind, localized for display. The stored value stays English.
func localizedKind(_ kind: String) -> LocalizedStringResource {
    LocalizedStringResource(stringLiteral: kind)
}
