// Suggested links: notes that share ideas with this one, found on this computer by matching words.
// Only ever offered: nothing here makes a link. A port of SlipboxCore's Suggest.swift (same scores,
// stems and stop words) so the Mac and the iPhone suggest the same notes.
import { SB } from './core.js';

// A pair dismissed with "Not related", order free.
export const notRelatedKey = (a, b) => [a, b].sort().join('|');

const BREAKS = /[.,;:!?()\n"“”—–،؛؟]/u;
const WORD = /[\p{L}\p{N}'’]+/gu;
const len = s => [...s].length;

// A light stem, so "framings" meets "framing" and "teams" meets "team". Arabic loses its article.
export function stem(w) {
  if (w.endsWith("'s") || w.endsWith('’s')) w = w.slice(0, -2);
  if (w && w.charCodeAt(0) < 128) {
    if (w.endsWith('ies') && len(w) > 4) return w.slice(0, -3) + 'y';
    if (w.endsWith('sses')) return w.slice(0, -2);
    if (w.endsWith('s') && !w.endsWith('ss') && !w.endsWith('us') && !w.endsWith('is') && len(w) > 3) return w.slice(0, -1);
    return w;
  }
  for (const p of ['وال', 'بال', 'فال', 'كال', 'لل', 'ال']) if (w.startsWith(p) && len(w) - len(p) >= 3) return w.slice(p.length);
  return w;
}

// A note's content words, stemmed, each with the first way the note writes it, and its two-word phrases.
export function wordBag(note) {
  const words = new Map(), bigrams = new Map();
  const text = (note.title || '') + '\n' + SB.plain(note.body).replace(/\[\[[^\]]*\]\]/g, ' ');
  for (const clause of text.split(BREAKS)) {
    let prev = null;
    for (const raw of clause.match(WORD) || []) {
      const surface = raw.replace(/^['’]+|['’]+$/g, '');
      const lower = surface.toLowerCase();
      if (len(lower) < 3 || STOP.has(lower) || /^\p{N}+$/u.test(lower)) { prev = null; continue; }
      const s = stem(lower);
      if (!words.has(s)) words.set(s, lower);
      if (prev) { const k = prev.stem + ' ' + s; if (!bigrams.has(k)) bigrams.set(k, prev.surface + ' ' + lower); }
      prev = { stem: s, surface: lower };
    }
  }
  return { words, bigrams };
}

// Up to `limit` notes worth linking to `id`, best first: [{id, shared, score, strength}]. Skips the
// note's own links, notes that link to it, its parent and children, and pairs marked not related.
export function suggestLinks(id, notes, notRelated = new Set(), limit = 3) {
  const note = notes.find(n => n.id === id);
  if (!note || notes.length <= 2) return [];
  const docs = new Map(); notes.forEach(n => { if (!docs.has(n.id)) docs.set(n.id, wordBag(n)); });
  const df = new Map(); for (const bag of docs.values()) for (const t of bag.words.keys()) df.set(t, (df.get(t) || 0) + 1);
  const N = notes.length;
  const idf = t => { const d = df.get(t) || 1; return d / N > 0.5 ? 0 : Math.log(N / d); };
  const idfSum = p => p.split(' ').reduce((a, w) => a + idf(w), 0);
  const mine = docs.get(id);
  const skip = new Set([...note.links.map(l => l.to), ...notes.filter(n => n.links.some(l => l.to === id)).map(n => n.id), SB.parentOf(id), ...notes.filter(n => SB.parentOf(n.id) === id).map(n => n.id)]);
  const out = [];
  for (const other of notes) {
    if (other.id === id || skip.has(other.id) || notRelated.has(notRelatedKey(id, other.id))) continue;
    const theirs = docs.get(other.id);
    const phrases = [...mine.bigrams.keys()].filter(k => theirs.bigrams.has(k));
    const words = [...mine.words.keys()].filter(k => theirs.words.has(k));
    let score = 0;
    phrases.forEach(p => { score += 1.5 * idfSum(p); });
    words.forEach(w => { score += idf(w); });
    if (score < 2.6) continue;
    const inPhrase = new Set(phrases.flatMap(p => p.split(' ')));
    const named = phrases.sort((a, b) => idfSum(b) - idfSum(a) || (a < b ? -1 : a > b ? 1 : 0)).map(p => mine.bigrams.get(p))
      .concat(words.filter(w => !inPhrase.has(w) && idf(w) > 0).sort((a, b) => idf(b) - idf(a) || (a < b ? -1 : a > b ? 1 : 0)).map(w => mine.words.get(w)));
    out.push({ id: other.id, shared: named.slice(0, 3), score, strength: score >= 7 ? 3 : score >= 4.5 ? 2 : 1 });
  }
  return out.sort((a, b) => b.score - a.score || SB.cmpId(a.id, b.id)).slice(0, limit);
}

const STOP = new Set([
  'the', 'and', 'for', 'are', 'but', 'not', 'you', 'all', 'any', 'can', 'had', 'her', 'was', 'one', 'our', 'out',
  'has', 'him', 'his', 'how', 'its', 'may', 'new', 'now', 'old', 'see', 'two', 'way', 'who', 'did', 'get', 'got',
  'let', 'say', 'she', 'too', 'use', 'yet', 'own', 'off', 'per', 'via', 'why', 'about', 'above', 'after', 'again',
  'against', 'also', 'because', 'been', 'before', 'being', 'below', 'between', 'both', 'does', 'doing', 'down',
  'during', 'each', 'even', 'every', 'from', 'further', 'have', 'having', 'here', 'into', 'itself', 'just', 'more',
  'most', 'much', 'must', 'only', 'other', 'over', 'same', 'should', 'some', 'such', 'than', 'that', 'their',
  'them', 'then', 'there', 'these', 'they', 'this', 'those', 'through', 'under', 'until', 'very', 'what', 'when',
  'where', 'which', 'while', 'with', 'would', 'will', 'your', 'could', 'into', 'like', 'make', 'makes', 'made',
  'many', 'often', 'unless', 'rather', 'whether', 'within', 'without', 'less', 'few', 'lot', 'thing', 'things',
  'something', 'anything', 'nothing', "one's", "it's", "don't", "doesn't", "isn't", "can't", "won't", "they're",
  "there's", "that's", 'turn', 'turns', 'keep', 'keeps', 'goes', 'comes', 'take', 'takes', 'gets', 'different',
  'mean', 'means', 'tend', 'tends', 'show', 'shows', 'need', 'needs', 'ways', 'better', 'extra', 'first', 'else',
  'still', 'well', 'good', 'great', 'really', 'seem', 'seems', 'become', 'becomes', 'kind', 'part',
  'من', 'في', 'على', 'إلى', 'الى', 'عن', 'أن', 'إن', 'ان', 'هذا', 'هذه', 'ذلك', 'تلك', 'التي', 'الذي', 'الذين',
  'ما', 'لا', 'لم', 'لن', 'مع', 'كان', 'كانت', 'يكون', 'تكون', 'كل', 'قد', 'لقد', 'ثم', 'أو', 'او', 'بل', 'لكن',
  'حتى', 'عند', 'عندما', 'بين', 'بعد', 'قبل', 'حين', 'كما', 'مثل', 'غير', 'أي', 'اي', 'هو', 'هي', 'هم', 'نحن',
  'أنت', 'انت', 'أنا', 'انا', 'فيه', 'فيها', 'منه', 'منها', 'عليه', 'عليها', 'إذا', 'اذا', 'لأن', 'لان', 'أكثر',
  'اكثر', 'أيضا', 'ايضا', 'وهو', 'وهي', 'التى', 'هناك', 'هنا', 'ليس', 'ليست', 'كيف', 'لماذا', 'متى', 'أين'
]);
