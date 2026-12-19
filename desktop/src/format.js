// Formatting (desktop D1, iPhone item 6): the Markdown a note's body may carry, read one line at a time.
// A port of ios/SlipboxCore Formatting.swift and the "[[" helpers in Text.swift, so both apps read a note
// the same way. Offsets are UTF-16 code units (JavaScript's own string indexes), as on the iPhone.
//
// Inline: **bold**, *italic* or _italic_, ~~strike~~, ==highlight==, `code`, [[id]]. They nest and combine
// on one line ("**bold _italic_ inside**", "***both***"). Lines: "# heading", "> quote", "- item", "- [ ] task".

export const S = { bold: 1, italic: 2, strike: 4, mark: 8, code: 16, link: 32 };

const STAR = 0x2A, UNDER = 0x5F, TILDE = 0x7E, EQUALS = 0x3D, TICK = 0x60, OPEN = 0x5B, CLOSE = 0x5D, HASH = 0x23, GT = 0x3E, DASH = 0x2D, SPACE = 0x20, X = 0x78, XX = 0x58;
const isSpace = c => c === 0x20 || c === 0x09 || c === 0xA0 || c === 0x0A || c === 0x0D;
const WORD = /^[\p{L}\p{N}\p{M}]$/u;
const isWordChar = c => WORD.test(String.fromCharCode(c));

// --- IDs and inline links (Text.swift) ---------------------------------------
const digits = s => String(s).replace(/[\u0660-\u0669]/g, c => String(c.charCodeAt(0) - 0x0660)).replace(/[\u06F0-\u06F9]/g, c => String(c.charCodeAt(0) - 0x06F0));
export const toId = s => digits(s).toLowerCase().replace(/\s+/g, '');
const LINK_RE = /\[\[\s*([0-9a-z\u0660-\u0669\u06F0-\u06F9]+)\s*\]\]/g;
export const inlineLinkIds = body => [...String(body || '').matchAll(LINK_RE)].map(m => toId(m[1]));

// --- reading a line -------------------------------------------------------------
function lineStyle(t) {
  const at = i => (i < t.length ? t.charCodeAt(i) : -1);
  let hashes = 0;
  while (at(hashes) === HASH) hashes++;
  if (hashes >= 1 && hashes <= 3 && at(hashes) === SPACE) return { kind: 'heading', level: hashes, prefix: hashes + 1 };
  if (at(0) === GT) return { kind: 'quote', prefix: at(1) === SPACE ? 2 : 1 };
  if ((at(0) === DASH || at(0) === STAR) && at(1) === SPACE) {
    if (at(2) === OPEN && at(4) === CLOSE && (at(5) === SPACE || at(5) === -1) && at(3) !== -1) {
      const m = at(3);
      if (m === SPACE) return { kind: 'task', done: false, prefix: Math.min(6, t.length) };
      if (m === X || m === XX) return { kind: 'task', done: true, prefix: Math.min(6, t.length) };
    }
    return { kind: 'bullet', prefix: 2 };
  }
  return { kind: 'plain', prefix: 0 };
}

const DELIMS = [
  { chars: '**', style: S.bold },
  { chars: '~~', style: S.strike },
  { chars: '==', style: S.mark },
  { chars: '*', style: S.italic },
  { chars: '_', style: S.italic }
];

function parseInline(t, lo0, hi0) {
  const runs = [];
  const add = (start, end, style, marker, link) => { if (end > start) runs.push({ start, end, style, marker: !!marker, link: link || null }); };
  const matches = (d, i, hi) => i + d.chars.length <= hi && t.startsWith(d.chars, i);
  const findChar = (c, from, hi) => { for (let k = from; k < hi; k++) if (t.charCodeAt(k) === c) return k; return -1; };
  const closer = (d, from, hi) => {
    let j = from + 1;
    while (j + d.chars.length <= hi) {
      if (t.charCodeAt(j) === TICK) { const end = findChar(TICK, j + 1, hi); if (end >= 0) { j = end + 1; continue; } }
      if (matches(d, j, hi) && !isSpace(t.charCodeAt(j - 1))) {
        if (d.chars.length === 1) {
          const c = d.chars.charCodeAt(0);
          const lone = t.charCodeAt(j - 1) !== c && (j + 1 >= hi || t.charCodeAt(j + 1) !== c);
          const wordEnd = c !== UNDER || j + 1 >= hi || !isWordChar(t.charCodeAt(j + 1));
          if (lone && wordEnd) return j;
        } else {
          let k = j;
          while (k + d.chars.length < hi && t.charCodeAt(k + d.chars.length) === d.chars.charCodeAt(0)) k++;
          return k;
        }
      }
      j++;
    }
    return -1;
  };
  const parse = (lo, hi, style) => {
    let i = lo, textStart = lo;
    outer: while (i < hi) {
      const c = t.charCodeAt(i);
      // `code`: nothing inside is read.
      if (c === TICK) {
        const j = findChar(TICK, i + 1, hi);
        if (j > i + 1) {
          add(textStart, i, style);
          add(i, i + 1, style | S.code, true); add(i + 1, j, style | S.code); add(j, j + 1, style | S.code, true);
          i = j + 1; textStart = i; continue;
        }
      }
      // [[id]]
      if (c === OPEN && i + 1 < hi && t.charCodeAt(i + 1) === OPEN) {
        let j = -1;
        for (let k = i + 2; k < hi; k++) { const ck = t.charCodeAt(k); if (ck === CLOSE || ck === OPEN) { j = k; break; } }
        if (j > i + 2 && t.charCodeAt(j) === CLOSE && j + 1 < hi && t.charCodeAt(j + 1) === CLOSE) {
          const raw = t.slice(i + 2, j), id = toId(raw);
          if (id && inlineLinkIds(`[[${raw}]]`)[0] === id) {
            add(textStart, i, style);
            add(i, i + 2, style | S.link, true); add(i + 2, j, style | S.link, false, id); add(j, j + 2, style | S.link, true);
            i = j + 2; textStart = i; continue;
          }
        }
      }
      for (const d of DELIMS) {
        if (style & d.style || !matches(d, i, hi)) continue;
        const after = i + d.chars.length;
        if (!(after < hi) || isSpace(t.charCodeAt(after))) continue;
        if (d.chars.length === 1) {
          const ch = d.chars.charCodeAt(0);
          if (t.charCodeAt(after) === ch || (i > lo && t.charCodeAt(i - 1) === ch)) continue;
          if (ch === UNDER && i > 0 && isWordChar(t.charCodeAt(i - 1))) continue;
        }
        const j = closer(d, after - 1, hi);
        if (!(j > after)) continue;
        add(textStart, i, style);
        add(i, after, style | d.style, true);
        parse(after, j, style | d.style);
        add(j, j + d.chars.length, style | d.style, true);
        i = j + d.chars.length; textStart = i;
        continue outer;
      }
      i++;
    }
    add(textStart, hi, style);
  };
  parse(lo0, hi0, 0);
  return runs;
}

// One line (no line breaks in it) → { kind, level?, done?, prefix, runs: [{ start, end, style, marker, link }] }.
export function formatLine(line) {
  const ls = lineStyle(line);
  return Object.assign(ls, { runs: parseInline(line, ls.prefix, line.length) });
}

// The visible text of a line with its styles, markers dropped: for previews and the reading view.
export const formattedText = (f, line) => f.runs.filter(r => !r.marker && r.end > r.start).map(r => ({ text: line.slice(r.start, r.end), style: r.style, link: r.link }));

// A body with its Markdown markers taken out, for one-line previews (inline links stay as [[id]]).
export function stripMarkers(body) {
  return String(body || '').split('\n').map(line => { const f = formatLine(line); return f.runs.filter(r => !r.marker || (r.style & S.link)).map(r => line.slice(r.start, r.end)).join(''); }).join('\n');
}

// --- commands ------------------------------------------------------------------
export const COMMANDS = {
  bold: { marker: '**' }, italic: { marker: '_' }, highlight: { marker: '==' }, strike: { marker: '~~' }, code: { marker: '`' },
  heading: { prefix: '# ' }, bullet: { prefix: '- ' }, task: { prefix: '- [ ] ' }, quote: { prefix: '> ' }, link: {}
};
const sameLine = (a, b) => a.kind === b.kind && (a.kind !== 'heading' || a.level === b.level) && (a.kind !== 'task' || a.done === b.done);

// Applies a command to the selection [lo, hi). Inline styles wrap the selection, or unwrap it when it's already
// wrapped; with nothing selected they insert a pair with the caret between. Line styles toggle the marker on
// every line the selection touches. Link inserts "[[" (the suggestions take it from there). → { text, lo, hi }
export function applyFormat(cmd, text, selLo, selHi) {
  const u = String(text);
  const lo = Math.max(0, Math.min(selLo, u.length)), hi = Math.max(lo, Math.min(selHi, u.length));
  const c = COMMANDS[cmd]; if (!c) return { text: u, lo, hi };
  if (cmd === 'link') return { text: u.slice(0, lo) + '[[' + u.slice(hi), lo: lo + 2, hi: lo + 2 };
  if (c.marker) {
    const m = c.marker, n = m.length;
    let end = hi;
    while (end > lo && isSpace(u.charCodeAt(end - 1))) end--;      // keep a trailing space outside
    if (lo >= n && end + n <= u.length && u.slice(lo - n, lo) === m && u.slice(end, end + n) === m)
      return { text: u.slice(0, lo - n) + u.slice(lo, end) + u.slice(end + n), lo: lo - n, hi: end - n };
    const inner = u.slice(lo, end);
    if (inner.length >= 2 * n && inner.startsWith(m) && inner.endsWith(m))
      return { text: u.slice(0, lo) + u.slice(lo + n, end - n) + u.slice(end), lo, hi: end - 2 * n };
    return { text: u.slice(0, lo) + m + inner + m + u.slice(end), lo: lo + n, hi: end + n };
  }
  const prefix = c.prefix;
  let s = lo; while (s > 0 && u.charCodeAt(s - 1) !== 0x0A) s--;
  const starts = [s];
  for (let k = s; k < hi; k++) if (u.charCodeAt(k) === 0x0A && k + 1 <= hi) starts.push(k + 1);
  const lines = starts.map(start => { let e = start; while (e < u.length && u.charCodeAt(e) !== 0x0A) e++; const st = lineStyle(u.slice(start, e)); return { start, len: st.prefix, st }; });
  const target = lineStyle(prefix + 'x');
  const removing = lines.every(l => sameLine(l.st, target) || (target.kind === 'task' && l.st.kind === 'task'));
  const added = removing ? 0 : prefix.length;
  let out = u, total = 0;
  for (let i = lines.length - 1; i >= 0; i--) { const l = lines[i]; out = out.slice(0, l.start) + (removing ? '' : prefix) + out.slice(l.start + l.len); total += added - l.len; }
  const first = lines[0];
  const newLo = lo >= first.start + first.len ? lo + added - first.len : first.start + added;
  return { text: out, lo: newLo, hi: Math.max(newLo, hi + total) };
}

// The inline styles at a caret: for showing which Format menu items are on.
export function styleAt(caret, text) {
  const u = String(text), c = Math.max(0, Math.min(caret, u.length));
  let s = c; while (s > 0 && u.charCodeAt(s - 1) !== 0x0A) s--;
  let e = c; while (e < u.length && u.charCodeAt(e) !== 0x0A) e++;
  const f = formatLine(u.slice(s, e)), at = c - s;
  const run = f.runs.find(r => !r.marker && r.start < at && at <= r.end) || f.runs.find(r => !r.marker && r.start === at);
  return run ? run.style : 0;
}

// --- typing [[ (iPhone item 5) ---------------------------------------------------
// The "[[" the caret is in, if any: "[[" followed by up to 40 characters with no "[", "]" or line break.
export function openInlineLink(text, caret) {
  const u = String(text);
  if (caret < 2 || caret > u.length) return null;
  for (let i = caret; i >= 2; i--) {
    const c = u.charCodeAt(i - 1);
    if (c === OPEN && u.charCodeAt(i - 2) === OPEN) {
      if (caret - i > 40) return null;
      return { start: i - 2, end: caret, query: u.slice(i, caret).trim() };
    }
    if (c === OPEN || c === CLOSE || c === 0x0A || c === 0x0D) return null;
  }
  return null;
}

// Replaces the open "[[query" (and a "]]" right after the caret, if the editor closed it) with "[[id]]".
export function completeInlineLink(text, open, id) {
  const u = String(text);
  let end = Math.min(open.end, u.length);
  if (end + 1 < u.length && u.charCodeAt(end) === CLOSE && u.charCodeAt(end + 1) === CLOSE) end += 2;
  const link = `[[${id}]]`;
  return { text: u.slice(0, open.start) + link + u.slice(end), caret: open.start + link.length };
}

// The notes to offer for "[[query": search's ranking (exact ID, ID prefix, title, body), or the most recently
// opened notes when nothing is typed yet. Never the note being edited. `notes` are live notes in Luhmann order.
export function inlineLinkSuggestions(query, notes, excluding, limit = 6) {
  const q = String(query || '').trim().toLowerCase();
  let ids;
  if (!q) ids = notes.map((n, i) => ({ n, i })).sort((a, b) => (b.n.visited || 0) - (a.n.visited || 0) || a.i - b.i).map(x => x.n.id);
  else ids = notes.map((n, i) => { const t = (n.title || '').toLowerCase(), b = (n.body || '').toLowerCase(); const sc = n.id === q ? 0 : n.id.startsWith(q) ? 1 : t.includes(q) ? 2 : b.includes(q) ? 3 : 9; return { n, sc, i }; }).filter(x => x.sc < 9).sort((a, b) => a.sc - b.sc || a.i - b.i).slice(0, 8).map(x => x.n.id);
  return ids.filter(id => id !== excluding).slice(0, limit);
}
