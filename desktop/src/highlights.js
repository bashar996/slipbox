// Highlights import (D7): Kindle (My Clippings.txt or the app's exported notebook), Readwise (its export
// API's JSON) and PDF highlights become inbox slips, with one literature note per book listing them with
// their pages. Nothing becomes a permanent note until it is written; highlights already in the box are
// skipped. A port of SlipboxCore's Highlights.swift, with the same tests, so both apps import alike.
import { SB } from './core.js';

const trim = s => String(s || '').trim();
// The text a duplicate is judged by: lower case, quote marks and punctuation at the ends dropped, spaces collapsed.
export const normalizedQuote = s => String(s || '').toLowerCase().replace(/\s+/g, ' ').replace(/^[\s“”"'‘’«».…,;:]+|[\s“”"'‘’«».…,;:]+$/g, '');
const hid = h => normalizedQuote(h.text);
const bookId = b => b.origin + '|' + b.title.toLowerCase();

// Merges books with the same title and drops repeated highlights inside each (Kindle keeps every edit).
export function mergeBooks(books) {
  const order = [], byId = new Map();
  for (const b of books) {
    const k = bookId(b);
    if (byId.has(k)) { const have = byId.get(k); have.highlights = have.highlights.concat(b.highlights); if (!have.author) have.author = b.author; }
    else { order.push(k); byId.set(k, { ...b, highlights: b.highlights.slice() }); }
  }
  return order.map(k => { const b = byId.get(k), seen = new Set(); b.highlights = b.highlights.filter(h => { const i = hid(h); if (!i || seen.has(i)) return false; seen.add(i); return true; }); return b; }).filter(b => b.highlights.length);
}

// "Range: Why Generalists Triumph (David Epstein)" → title and author.
export function splitTitleAuthor(head) {
  const h = trim(head);
  if (!h.endsWith(')')) return [h, ''];
  const open = h.lastIndexOf('('); if (open < 0) return [h, ''];
  const author = trim(h.slice(open + 1, -1)), title = trim(h.slice(0, open));
  return title ? [title, author] : [h, ''];
}
const first = (s, re) => { const m = s.match(re); return m ? m[1] : ''; };

export function parseMyClippings(text) {
  const books = [];
  const clean = String(text).replace(/\uFEFF/g, '').replace(/\r\n/g, '\n');
  for (const entry of clean.split('==========')) {
    const lines = entry.split('\n').map(l => l.trim());
    while (lines.length && !lines[0]) lines.shift();
    if (lines.length < 2) continue;
    const head = lines[0], meta = lines[1], body = lines.slice(2).join('\n').trim();
    if (!body) continue;
    const [title, author] = splitTitleAuthor(head), lower = meta.toLowerCase();
    const page = first(meta, /page\s+([0-9ivxlcdm]+)/i), location = first(meta, /location\s+([0-9]+(?:-[0-9]+)?)/i);
    if (lower.includes('bookmark')) continue;
    if (lower.includes('your note')) {
      // A note belongs to the last highlight of the book on the same page or location.
      for (let bi = books.length - 1; bi >= 0; bi--) {
        if (books[bi].title !== title) continue;
        const hs = books[bi].highlights;
        for (let hi = hs.length - 1; hi >= 0; hi--) if ((page && hs[hi].page === page) || !location || !hs[hi].page) { hs[hi].note = body; break; }
        break;
      }
      continue;
    }
    books.push({ title, author, origin: 'Kindle', highlights: [{ text: body, page, note: '' }] });
  }
  return mergeBooks(books);
}

export function decodeEntities(s) {
  let out = String(s);
  for (const [k, v] of [['&lt;', '<'], ['&gt;', '>'], ['&quot;', '"'], ['&#39;', "'"], ['&apos;', "'"], ['&nbsp;', ' ']]) out = out.split(k).join(v);
  out = out.replace(/&#(x?)([0-9a-fA-F]+);/g, (m, x, n) => { const c = parseInt(n, x ? 16 : 10); try { return String.fromCodePoint(c); } catch (e) { return m; } });
  return out.split('&amp;').join('&');
}
const stripTags = s => s.replace(/<[^>]+>/g, '').replace(/\s+/g, ' ').trim();
const firstDiv = (html, cls) => { const m = html.match(new RegExp(`<div[^>]*class\\s*=\\s*['"]${cls}['"][^>]*>([\\s\\S]*?)</div>`, 'i')); return m ? stripTags(m[1]) : ''; };

export function parseKindleNotebook(html) {
  const title = decodeEntities(firstDiv(html, 'bookTitle')), author = decodeEntities(firstDiv(html, 'authors'));
  if (!title) return [];
  // Headings and texts alternate. Kindle sometimes closes noteText with </h3>.
  const re = /<(?:div|h3)[^>]*class\s*=\s*['"](noteHeading|noteText)['"][^>]*>([\s\S]*?)<\/(?:div|h3)>/gi;
  const highlights = []; let pending = null;
  for (const m of html.matchAll(re)) {
    const kind = m[1], inner = decodeEntities(stripTags(m[2]));
    if (kind === 'noteHeading') pending = { isNote: inner.toLowerCase().startsWith('note'), page: first(inner, /page\s+([0-9ivxlcdm]+)/i) };
    else if (pending) {
      if (pending.isNote) { for (let i = highlights.length - 1; i >= 0; i--) if (highlights[i].page === pending.page || !pending.page) { highlights[i].note = inner; break; } }
      else highlights.push({ text: inner, page: pending.page, note: '' });
      pending = null;
    }
  }
  return mergeBooks([{ title, author, origin: 'Kindle', highlights }]);
}

// One page of GET https://readwise.io/api/v2/export/. Returns the books and the next page's cursor.
export function parseReadwiseExport(json) {
  const page = typeof json === 'string' ? JSON.parse(json) : json;
  const books = (page.results || []).map(b => ({ title: b.readable_title || b.title || '', author: b.author || '', origin: 'Readwise',
    highlights: (b.highlights || []).filter(h => h.is_deleted !== true).map(h => ({ text: h.text, page: h.location_type === 'page' && h.location != null ? String(h.location) : '', note: h.note || '' })) }));
  return { books: mergeBooks(books.filter(b => b.title)), next: page.nextPageCursor != null ? String(page.nextPageCursor) : null };
}

// PDF highlights, from what pdf.js reads: per page, its highlight annotations (quad points, comment) and its
// text items. A highlight's text is the text whose middle falls inside its quads.
export function pdfHighlightsFromPages(pages, title, author = '') {
  const highlights = [];
  for (const p of pages) {
    for (const a of p.annotations) {
      const quads = [];
      const q = a.quadPoints || [];
      if (q.length && Array.isArray(q[0])) q.forEach(pts => quads.push(boxOf(pts.flatMap(pt => [pt.x, pt.y]))));
      else for (let i = 0; i + 7 < q.length; i += 8) quads.push(boxOf(q.slice(i, i + 8)));
      if (!quads.length && a.rect) quads.push({ x0: a.rect[0], y0: a.rect[1], x1: a.rect[2], y1: a.rect[3] });
      const words = p.items.filter(it => { const cx = it.x + it.w / 2, cy = it.y + it.h / 2; return quads.some(b => cx >= b.x0 - 1 && cx <= b.x1 + 1 && cy >= b.y0 - 2 && cy <= b.y1 + 2); });
      const text = words.map(w => w.str).join(' ').replace(/\s+/g, ' ').replace(/-\s(?=[a-z])/g, '').trim();
      if (text) highlights.push({ text, page: String(p.label || p.number), note: trim(a.contents) });
    }
  }
  return mergeBooks([{ title, author, origin: 'PDF', highlights }]);
}
const boxOf = v => { const xs = [v[0], v[2], v[4], v[6]], ys = [v[1], v[3], v[5], v[7]]; return { x0: Math.min(...xs), x1: Math.max(...xs), y0: Math.min(...ys), y1: Math.max(...ys) }; };

// --- into the box ---------------------------------------------------------------------------------
const stripPageSuffix = s => String(s).split('\n')[0].replace(/\s*\(p\.\s*[^)]*\)\s*$/, '');
export function knownQuotes(d) {
  const out = new Set();
  d.fleeting.forEach(f => out.add(normalizedQuote(stripPageSuffix(f.text))));
  d.lit.forEach(l => { out.add(normalizedQuote(l.text)); l.text.split('\n').forEach(line => out.add(normalizedQuote(stripPageSuffix(line)))); });
  return out;
}
// True when the highlight is already somewhere in the box: a slip, a literature note, or a note's text.
export function hasHighlight(d, h, known) {
  const q = hid(h);
  if ((known || knownQuotes(d)).has(q)) return true;
  return q.length >= 24 && d.notes.some(n => normalizedQuote(n.body).includes(q));
}
// “Quote” (p. 112)
export const quoteLine = h => { const q = '“' + trim(h.text).replace(/^[“”"]+|[“”"]+$/g, '') + '”'; return h.page ? `${q} (p. ${h.page})` : q; };
const isHighlightsNote = l => !l.page && l.text.split('\n').filter(x => x).every(x => x.startsWith('“'));
export const nextLitId = lit => 'L-' + (lit.reduce((m, l) => Math.max(m, parseInt(String(l.id).replace(/[^0-9]/g, ''), 10) || 0), 0) + 1);

function capture(d, text, origin, now) {
  const t = trim(text); if (!t) return;
  let fid = 'f' + now, bump = 1;
  while (d.fleeting.some(f => f.id === fid)) fid = 'f' + (now + bump++);
  let at = d.fleeting.findIndex(f => f.ts <= now); if (at < 0) at = d.fleeting.length;
  d.fleeting.splice(at, 0, { id: fid, text: t, origin, ts: now });
}

// Sends the picked highlights to the inbox, one slip each, and adds them to the book's literature note
// (made, with its source, the first time). Mutates d. Returns how many went.
export function importHighlights(d, book, picked, now) {
  const known = knownQuotes(d), seen = new Set();
  const fresh = picked.filter(h => { const i = hid(h); if (hasHighlight(d, h, known) || seen.has(i)) return false; seen.add(i); return true; });
  if (!fresh.length) return 0;
  let src = (d.sources.find(s => (s.title || '').toLowerCase() === book.title.toLowerCase()) || {}).id;
  if (!src) {
    let sid = 's' + now, bump = 1;
    while (d.sources.some(s => s.id === sid)) sid = 's' + (now + bump++);
    d.sources.push({ id: sid, author: book.author, year: '', title: book.title, kind: book.origin === 'PDF' ? 'Paper' : 'Book' });
    src = sid;
  }
  const lines = fresh.map(quoteLine);
  const li = d.lit.findIndex(l => l.src === src && isHighlightsNote(l));
  if (li >= 0) d.lit[li].text += '\n' + lines.join('\n');
  else d.lit.push({ id: nextLitId(d.lit), src, text: lines.join('\n'), page: '' });
  // Oldest first into the inbox, so the book's first highlight ends up on top.
  for (let k = fresh.length - 1; k >= 0; k--) {
    const h = fresh[k];
    let text = quoteLine(h);
    if (trim(h.note)) text += '\nYour note: ' + trim(h.note);
    capture(d, text, `${book.origin} · ${SB.trunc(book.title, 40)}`, now + (fresh.length - 1 - k));
  }
  return fresh.length;
}
