// Suggested links (build list item 12): notes that share ideas with this one, found on the device by
// matching words. Only ever offered: nothing here makes a link.

import Foundation

public struct LinkSuggestion: Equatable, Sendable, Identifiable {
    public var id: String
    /// What both notes mention, as written in the note being read: shared phrases first, then words. At most 3.
    public var shared: [String]
    public var score: Double
    /// 1 to 3, for the match-strength marks.
    public var strength: Int
}

/// A pair dismissed with "Not related", order free.
public func notRelatedKey(_ a: String, _ b: String) -> String { [a, b].sorted().joined(separator: "|") }

/// Up to `limit` notes worth linking to `id`, best first. Skips the note's own links, the notes that
/// link to it, its parent and children (already connected by the sequence) and pairs marked not related.
public func suggestLinks(for id: String, in notes: [Note], notRelated: Set<String> = [], limit: Int = 3) -> [LinkSuggestion] {
    guard let note = notes.first(where: { $0.id == id }), notes.count > 2 else { return [] }
    let docs = Dictionary(notes.map { ($0.id, WordBag($0)) }, uniquingKeysWith: { a, _ in a })
    // Document frequency over the box: a word in most notes says little.
    var df: [String: Int] = [:]
    for bag in docs.values {
        for t in bag.terms { df[t, default: 0] += 1 }
    }
    let n = Double(notes.count)
    let idf = { (t: String) -> Double in
        let d = Double(df[t] ?? 1)
        return d / n > 0.5 ? 0 : log(n / d)
    }
    let mine = docs[id]!
    let skip = Set(note.links.map(\.to))
        .union(notes.filter { $0.links.contains { $0.to == id } }.map(\.id))
        .union([parentOf(id)])
        .union(notes.filter { parentOf($0.id) == id }.map(\.id))

    var out: [LinkSuggestion] = []
    for other in notes where other.id != id && !skip.contains(other.id) && !notRelated.contains(notRelatedKey(id, other.id)) {
        let theirs = docs[other.id]!
        let phrases = mine.bigrams.keys.filter { theirs.bigrams[$0] != nil }
        let words = mine.words.keys.filter { theirs.words[$0] != nil }
        var score = 0.0
        for p in phrases { score += 1.5 * p.split(separator: " ").reduce(0) { $0 + idf(String($1)) } }
        for w in words { score += idf(w) }
        guard score >= 2.6 else { continue }
        // Words already in a shared phrase aren't named twice.
        let inPhrase = Set(phrases.flatMap { $0.split(separator: " ").map(String.init) })
        let named = phrases.sorted { idfSum($0, idf) > idfSum($1, idf) || (idfSum($0, idf) == idfSum($1, idf) && $0 < $1) }.map { mine.bigrams[$0]! }
            + words.filter { !inPhrase.contains($0) && idf($0) > 0 }.sorted { idf($0) > idf($1) || (idf($0) == idf($1) && $0 < $1) }.map { mine.words[$0]! }
        let strength = score >= 7 ? 3 : score >= 4.5 ? 2 : 1
        out.append(LinkSuggestion(id: other.id, shared: Array(named.prefix(3)), score: score, strength: strength))
    }
    return Array(out.sorted { $0.score > $1.score || ($0.score == $1.score && cmpId($0.id, $1.id) < 0) }.prefix(limit))
}

private func idfSum(_ phrase: String, _ idf: (String) -> Double) -> Double {
    phrase.split(separator: " ").reduce(0) { $0 + idf(String($1)) }
}

/// A note's content words, stemmed, each with the first way the note writes it, and its two-word phrases.
struct WordBag {
    var words: [String: String] = [:]
    var bigrams: [String: String] = [:]
    var terms: Set<String> { Set(words.keys) }

    init(_ note: Note) {
        let text = note.title + "\n" + plain(note.body).replacing(/\[\[[^\]]*\]\]/, with: " ")
        var prev: (stem: String, surface: String)?
        // Phrases never cross a line break or punctuation: split into clauses first.
        let clauses = text.split(whereSeparator: { ".,;:!?()\n\"“”—–،؛؟".contains($0) })
        for clause in clauses {
        prev = nil
        for raw in clause.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "'" || $0 == "’") }) {
            let surface = String(raw).trimmingCharacters(in: CharacterSet(charactersIn: "'’"))
            let lower = surface.lowercased()
            guard lower.count >= 3, !wordStopList.contains(lower), !lower.allSatisfy(\.isNumber) else { prev = nil; continue }
            let s = stem(lower)
            if words[s] == nil { words[s] = surface.lowercased() }
            if let p = prev {
                let key = p.stem + " " + s
                if bigrams[key] == nil { bigrams[key] = p.surface + " " + lower }
            }
            prev = (s, lower)
        }
        }
    }
}

/// A light stem, so "framings" meets "framing" and "teams" meets "team". Arabic loses its article.
func stem(_ w: String) -> String {
    var w = w
    if w.hasSuffix("'s") || w.hasSuffix("’s") { w.removeLast(2) }
    if w.first.map({ $0.isASCII }) == true {
        if w.hasSuffix("ies"), w.count > 4 { return String(w.dropLast(3)) + "y" }
        if w.hasSuffix("sses") { return String(w.dropLast(2)) }
        if w.hasSuffix("s"), !w.hasSuffix("ss"), !w.hasSuffix("us"), !w.hasSuffix("is"), w.count > 3 { return String(w.dropLast()) }
        return w
    }
    for prefix in ["وال", "بال", "فال", "كال", "لل", "ال"] where w.hasPrefix(prefix) && w.count - prefix.count >= 3 {
        return String(w.dropFirst(prefix.count))
    }
    return w
}

let wordStopList: Set<String> = [
    // English
    "the", "and", "for", "are", "but", "not", "you", "all", "any", "can", "had", "her", "was", "one", "our", "out",
    "has", "him", "his", "how", "its", "may", "new", "now", "old", "see", "two", "way", "who", "did", "get", "got",
    "let", "say", "she", "too", "use", "yet", "own", "off", "per", "via", "why", "about", "above", "after", "again",
    "against", "also", "because", "been", "before", "being", "below", "between", "both", "does", "doing", "down",
    "during", "each", "even", "every", "from", "further", "have", "having", "here", "into", "itself", "just", "more",
    "most", "much", "must", "only", "other", "over", "same", "should", "some", "such", "than", "that", "their",
    "them", "then", "there", "these", "they", "this", "those", "through", "under", "until", "very", "what", "when",
    "where", "which", "while", "with", "would", "will", "your", "could", "into", "like", "make", "makes", "made",
    "many", "often", "unless", "rather", "whether", "within", "without", "less", "few", "lot", "thing", "things",
    "something", "anything", "nothing", "one's", "it's", "don't", "doesn't", "isn't", "can't", "won't", "they're",
    "there's", "that's", "turn", "turns", "keep", "keeps", "goes", "comes", "take", "takes", "gets", "different",
    "mean", "means", "tend", "tends", "show", "shows", "need", "needs", "ways", "better", "extra", "first", "else",
    "still", "well", "good", "great", "really", "seem", "seems", "become", "becomes", "kind", "part",
    // Arabic
    "من", "في", "على", "إلى", "الى", "عن", "أن", "إن", "ان", "هذا", "هذه", "ذلك", "تلك", "التي", "الذي", "الذين",
    "ما", "لا", "لم", "لن", "مع", "كان", "كانت", "يكون", "تكون", "كل", "قد", "لقد", "ثم", "أو", "او", "بل", "لكن",
    "حتى", "عند", "عندما", "بين", "بعد", "قبل", "حين", "كما", "مثل", "غير", "أي", "اي", "هو", "هي", "هم", "نحن",
    "أنت", "انت", "أنا", "انا", "فيه", "فيها", "منه", "منها", "عليه", "عليها", "إذا", "اذا", "لأن", "لان", "أكثر",
    "اكثر", "أيضا", "ايضا", "وهو", "وهي", "التى", "هناك", "هنا", "ليس", "ليست", "كيف", "لماذا", "متى", "أين",
]
