// Slipbox core: seed data + pure helpers (Luhmann IDs, graph, review, markdown). Ported from the design's slipbox-core.js.

  const DAY = 86400000, MIN = 60000, NOW = Date.now();
  const mk = o => Object.assign({ title: '', body: '', source: '', page: '', links: [], ownWords: false, oneIdea: false, edited: NOW, created: NOW, visited: NOW }, o);
  const N = (id, title, body, source, page, links, ago, extra) => mk(Object.assign({ id, title, body, source, page, links: links.map(([to, reason]) => ({ to, reason })), ownWords: true, oneIdea: true, edited: NOW - ago, created: NOW - ago, visited: NOW - ago }, extra || {}));

  const SEED = () => ({
    notes: [
      N('1', 'Cognitive diversity is about how people think, not who they are', 'Cognitive diversity means differences in how people represent a problem and search for solutions: their perspectives and heuristics. It correlates with background, but it is not the same thing.\n\nTreating the two as interchangeable makes teams look diverse on paper while thinking alike in the room.', 'page2007', '7', [['1a1', 'Separates the construct from its proxy.']], 21 * DAY),
      N('1a', 'Diverse problem-solvers can beat the best individual solvers on hard problems', 'A group of capable people who think differently can outperform a group of the individually best people, because the best tend to think alike and get stuck in the same places.\n\nThe condition matters: it holds when the problem is hard and everyone is competent.', 'page2007', '137', [['2a1', 'Applies the bonus to a specific phase of design.']], 8 * DAY),
      N('1a1', 'Identity diversity is only a proxy for cognitive diversity', 'Hiring for different backgrounds raises the odds of different ways of thinking, but it doesn\'t guarantee them. A team can be varied in identity and uniform in training, tools and incentives.', 'reynolds2017', '', [], 16 * DAY),
      N('1a2', 'The diversity bonus needs a hard problem', 'On routine problems, one good approach is enough and extra perspectives add little. The bonus appears when no single framing gets you all the way. That\'s when getting stuck in different places pays off.', 'page2007', '162', [['2a1', 'Hard problems are mostly in the divergent phase.']], 5 * DAY),
      N('1b', 'Diverse framings feel inefficient even when they help', 'Teams with more varied perspectives report less confidence and more friction, while performing better. The discomfort is the signal of extra processing, not of failure.', 'rock2016', '', [['3b', 'Explains why loud framings get rewarded: they feel smoother.']], 4 * DAY),
      N('2', 'Design is a process of alternating search and decision', 'Most accounts of the design process, however they draw it, describe the same rhythm: open up the space of possibilities, then close it down to commit.', '', '', [['2b', 'A second account of how the search actually happens.']], 30 * DAY),
      N('2a', 'The Double Diamond alternates divergence and convergence', 'Discover and Define form the first diamond (the problem), Develop and Deliver the second (the solution). Each diamond widens, then narrows.\n\nOn paper it reads as linear; in practice teams loop back between diamonds.', 'dc2007', '', [['1a', 'Where diversity theory meets process.']], 11 * DAY),
      N('2a1', 'Cognitive diversity pays off most in the divergent phases of design', 'When a team is generating options, different ways of framing a problem widen the search space; each person gets stuck in a different place. Once the team narrows down, the same differences turn into friction unless there\'s a shared frame to judge by.\n\nSo the payoff is uneven. It\'s highest at the start of each diamond and drops as decisions get made. This is why [[1a2]] matters: the bonus only shows up when the problem is hard enough to need many framings.', 'page2007', '162', [['1a2', ''], ['1b', 'Explains why teams cut divergence short.']], 4 * MIN),
      N('2a2', 'Convergence needs a shared frame to judge by', 'Narrowing down requires agreeing on what "better" means. Without explicit criteria, diverse teams argue past each other, each judging by their own frame.', '', '', [['3b', 'Without a shared frame, the loudest view becomes the frame.']], 3 * DAY),
      N('2b', 'Designers solve by proposing, not by analysing first', 'Designers tend to learn about a problem by putting forward a solution and seeing how it fails. The conjecture comes first; the analysis follows from it.', 'cross2006', '', [['2a', 'Proposing is how divergence actually happens: through artefacts.']], 26 * DAY),
      N('2b1', 'Sketching is a conversation with the problem', 'A sketch "talks back": it shows consequences the designer didn\'t intend, which reframes the problem. The material is a participant in the thinking.', 'schon1983', '', [['3c', '']], 7 * DAY),
      N('3', 'Facilitation shapes whose thinking gets heard', 'The format of a session decides which perspectives enter the discussion. Diversity on the team does nothing if the format filters it out.', '', '', [['1b', 'Facilitation is how the discomfort gets managed instead of avoided.']], 2 * DAY),
      N('3a', 'Group brainstorming loses ideas to production blocking', 'In open brainstorming, people wait their turn and forget or drop ideas. The same people working alone first, then pooling, produce more and better ideas.', 'diehl1987', '', [['3c', 'The experimental basis for silent ideation.']], 2 * DAY),
      N('3b', 'In open critique, the loudest framing wins', 'The first confident framing anchors the discussion. Others respond to it rather than offering their own, and the group converges before it has diverged.', '', '', [['2a2', 'A shared frame is the alternative to volume.']], 1 * DAY, { ownWords: false }),
      N('3c', 'Run silent ideation before group critique', 'Give everyone time to frame and sketch alone, then share. It protects divergent thinking from early convergence.', '', '', [['2a1', 'Protects divergence from early convergence.']], 1 * DAY),
      N('4', 'A slip-box is a conversation partner, not an archive', 'Notes earn their keep when they talk back: when a new idea lands next to an old one and changes it. Storage alone produces nothing.', 'ahrens2017', '', [], 40 * DAY, { oneIdea: false })
    ],
    fleeting: [
      { id: 'f1', text: 'diversity helps early but slows decisions later? check Page ch. 7', origin: 'Mobile · voice', ts: NOW - 1 * DAY },
      { id: 'f2', text: 'Reynolds & Lewis: speed, not just quality, improves w/ cognitive diversity', origin: 'Web clip', ts: NOW - 1 * DAY },
      { id: 'f3', text: 'crit sessions: loudest framing wins. silent sketching first?', origin: 'Desktop', ts: NOW - 2 * DAY },
      { id: 'f4', text: 'constraints as the shared frame for convergence?', origin: 'Mobile', ts: NOW - 2 * DAY },
      { id: 'f5', text: 'is "culture fit" hiring the opposite of cognitive diversity?', origin: 'Mobile', ts: NOW - 3 * DAY },
      { id: 'f6', text: 'Double Diamond looks linear on paper but teams loop back constantly', origin: 'Book margin', ts: NOW - 5 * DAY },
      { id: 'f7', text: 'what makes a problem "hard" enough for the diversity bonus?', origin: 'Book margin', ts: NOW - 6 * DAY }
    ],
    sources: [
      { id: 'page2007', author: 'Scott E. Page', year: '2007', title: 'The Difference', kind: 'Book' },
      { id: 'reynolds2017', author: 'Reynolds & Lewis', year: '2017', title: 'Teams Solve Problems Faster When They\'re More Cognitively Diverse', kind: 'Article' },
      { id: 'rock2016', author: 'Rock & Grant', year: '2016', title: 'Why Diverse Teams Are Smarter', kind: 'Article' },
      { id: 'dc2007', author: 'Design Council', year: '2007', title: 'Eleven Lessons: Managing Design in Eleven Global Brands', kind: 'Report' },
      { id: 'cross2006', author: 'Nigel Cross', year: '2006', title: 'Designerly Ways of Knowing', kind: 'Book' },
      { id: 'schon1983', author: 'Donald Schön', year: '1983', title: 'The Reflective Practitioner', kind: 'Book' },
      { id: 'diehl1987', author: 'Diehl & Stroebe', year: '1987', title: 'Productivity Loss in Brainstorming Groups', kind: 'Paper' },
      { id: 'ahrens2017', author: 'Sönke Ahrens', year: '2017', title: 'How to Take Smart Notes', kind: 'Book' }
    ],
    lit: [
      { id: 'L-12', src: 'page2007', text: 'Perspectives are ways of representing a problem; heuristics are ways of searching within one.', page: '7' },
      { id: 'L-14', src: 'page2007', text: 'Diverse groups beat the best individuals only when the problem is hard and the solvers are capable.', page: '162' },
      { id: 'L-21', src: 'cross2006', text: 'Designers learn what the problem is by trying out solutions, not by analysing first.', page: '' },
      { id: 'L-22', src: 'schon1983', text: 'The situation talks back to the designer; the drawing answers.', page: '' },
      { id: 'L-30', src: 'diehl1987', text: 'Waiting your turn blocks idea production; people working alone, then pooling, produce more.', page: '' },
      { id: 'L-31', src: 'reynolds2017', text: 'Teams high in cognitive diversity finished a strategy exercise faster, not just better.', page: '' },
      { id: 'L-40', src: 'rock2016', text: 'Diverse teams felt less confident in their answers while being more accurate.', page: '' },
      { id: 'L-50', src: 'ahrens2017', text: 'Writing is not the outcome of thinking; it is the medium in which thinking happens.', page: '' }
    ],
    index: [
      { term: 'Cognitive diversity', ids: ['1', '1a'] },
      { term: 'Design process', ids: ['2'] },
      { term: 'Double Diamond', ids: ['2a'] },
      { term: 'Design reasoning', ids: ['2b'] },
      { term: 'Facilitation', ids: ['3'] }
    ],
    projects: [
      { id: 'p1', kind: 'Essay', title: 'When to diversify a design team', items: [{ t: 'n', id: '1a' }, { t: 'n', id: '1a2' }, { t: 'b', text: 'If the bonus depends on the problem being hard, the next question is when, inside a project, the problems are hardest.' }, { t: 'n', id: '2a' }, { t: 'n', id: '2a1' }, { t: 'n', id: '2a2' }, { t: 'n', id: '3c' }] },
      { id: 'p2', kind: 'Workshop', title: 'Running inclusive critiques', items: [{ t: 'n', id: '3' }, { t: 'n', id: '3b' }, { t: 'n', id: '3c' }, { t: 'n', id: '1b' }] }
    ]
  });
  const EMPTY = () => ({ notes: [], fleeting: [], sources: [], lit: [], index: [], projects: [] });

  // --- Luhmann IDs ---
  const segs = id => String(id).match(/\d+|[a-z]+/g) || [];
  const isNum = s => /^\d/.test(s);
  const lv = s => { let v = 0; for (const c of s) v = v * 26 + (c.charCodeAt(0) - 96); return v; };
  const toL = v => { let s = ''; while (v > 0) { const r = (v - 1) % 26; s = String.fromCharCode(97 + r) + s; v = Math.floor((v - 1) / 26); } return s; };
  function cmpId(a, b) { const A = segs(a), B = segs(b); for (let i = 0; i < Math.max(A.length, B.length); i++) { if (A[i] == null) return -1; if (B[i] == null) return 1; if (A[i] === B[i]) continue; const na = isNum(A[i]), nb = isNum(B[i]); if (na && nb) return +A[i] - +B[i]; if (!na && !nb) return lv(A[i]) - lv(B[i]); return na ? -1 : 1; } return 0; }
  const parentOf = id => { const s = segs(id); s.pop(); return s.join(''); };
  const lineage = id => { const out = [id]; let p = parentOf(id); while (p) { out.push(p); p = parentOf(p); } return out; };
  const isValidId = id => /^\d+([a-z]+\d+)*[a-z]*$/.test(id);
  // all = every note incl. tombstones, so IDs are never reused
  function nextChild(pid, all) { const s = segs(pid); const numeric = !s.length || !isNum(s[s.length - 1]); let max = 0; all.forEach(n => { if (n.id !== pid && parentOf(n.id) === pid) { const last = segs(n.id).pop(); const v = numeric ? +last : lv(last); if (v > max) max = v; } }); return pid + (numeric ? String(max + 1) : toL(max + 1)); }

  const trunc = (t, n = 42) => { t = (t || '').trim() || 'Untitled'; return t.length > n ? t.slice(0, n - 1).trimEnd() + '…' : t; };
  function ago(ts) { const m = Math.round((Date.now() - ts) / MIN); if (m < 1) return 'just now'; if (m < 60) return `${m} min ago`; const h = Math.round(m / 60); if (h < 24) return `${h} h ago`; const d = Math.round(h / 24); if (d < 45) return `${d} day${d > 1 ? 's' : ''} ago`; const mo = Math.round(d / 30); return `${mo} months ago`; }
  const clone = o => JSON.parse(JSON.stringify(o));
  const reachable = (id, index) => { const lin = lineage(id); return index.some(e => e.ids.some(i => lin.includes(i))); };

  // The optional kinds of a link (build list item 4). Same raw values as SlipboxCore's LinkType.
  // A link keeps `type` only when it's one of these; untyped links have no `type` key at all.
  const LINK_TYPES = ['supports', 'contradicts', 'extends', 'example'];
  const cleanLink = l => { const o = { to: l.to, reason: l.reason || '' }; if (LINK_TYPES.includes(l.type)) o.type = l.type; return o; };

  function migrate(d) {
    const e = EMPTY(); d = Object.assign(e, d || {});
    ['notes', 'fleeting', 'sources', 'lit', 'index', 'projects'].forEach(k => { if (!Array.isArray(d[k])) d[k] = []; });
    d.notes = d.notes.filter(n => n && typeof n.id === 'string').map(n => mk(Object.assign({}, n, { links: Array.isArray(n.links) ? n.links.filter(l => l && l.to).map(cleanLink) : [] })));
    d.projects = d.projects.map(p => p.items ? p : Object.assign({}, p, { items: (p.ids || []).map(id => ({ t: 'n', id })) }));
    d.index = d.index.map(x => ({ term: x.term, ids: x.ids || [] }));
    return d;
  }
  function validateImport(obj) {
    const d = obj && (obj.d || obj);
    if (!d || !Array.isArray(d.notes)) return { error: 'That file doesn\'t look like a Slipbox export: no notes found.' };
    const bad = d.notes.find(n => !n || typeof n.id !== 'string' || !isValidId(n.id));
    if (bad) return { error: `Note ID "${bad && bad.id}" isn't a valid Luhmann ID.` };
    const ids = new Set(); for (const n of d.notes) { if (ids.has(n.id)) return { error: `Two notes share the ID ${n.id}.` }; ids.add(n.id); }
    return { d: migrate(d) };
  }

  // --- connections ---
  function connected(a, b, byId) {
    const A = byId[a], B = byId[b]; if (!A || !B) return false;
    if (A.links.some(l => l.to === b) || B.links.some(l => l.to === a)) return true;
    if (lineage(a).includes(b) || lineage(b).includes(a)) return true;
    return parentOf(a) === parentOf(b);
  }

  // --- graph ---
  function buildGraph(notes, mode, center, depth) {
    const byId = {}; notes.forEach(n => { byId[n.id] = n; });
    const edges = [], seen = {};
    notes.forEach(n => { const p = parentOf(n.id); if (p && byId[p]) edges.push({ a: p, b: n.id, type: 'seq' }); });
    notes.forEach(n => n.links.forEach(l => { if (!byId[l.to] || l.to === n.id) return; const k = [n.id, l.to].sort().join('|'); if (seen[k]) { if (l.reason.trim()) seen[k].weak = false; if (!seen[k].linkType && l.type) seen[k].linkType = l.type; return; } const e = { a: n.id, b: l.to, type: 'link', weak: !l.reason.trim(), linkType: l.type || null }; seen[k] = e; edges.push(e); }));
    const adj = {}; edges.forEach(e => { (adj[e.a] = adj[e.a] || new Set()).add(e.b); (adj[e.b] = adj[e.b] || new Set()).add(e.a); });
    const pos = {}; const clamp = v => Math.max(6, Math.min(94, v));
    if (mode === 'local' && byId[center]) {
      const r1 = [...(adj[center] || [])].sort(cmpId);
      pos[center] = { x: 50, y: 50, ring: 0 };
      const ang = {};
      r1.forEach((id, i) => { const a = -Math.PI / 2 + i * 2 * Math.PI / Math.max(r1.length, 1); ang[id] = a; pos[id] = { x: 50 + 30 * Math.cos(a), y: 50 + 33 * Math.sin(a), ring: 1 }; });
      if (depth > 1) {
        const groups = {};
        r1.forEach(id => (adj[id] || new Set()).forEach(j => { if (pos[j] || j === center) return; if (!groups[j]) groups[j] = id; }));
        const byParent = {}; Object.entries(groups).forEach(([j, p]) => (byParent[p] = byParent[p] || []).push(j));
        Object.entries(byParent).forEach(([p, kids]) => { kids.sort(cmpId).forEach((j, k) => { const a = ang[p] + (k - (kids.length - 1) / 2) * 0.32; pos[j] = { x: clamp(50 + 45 * Math.cos(a)), y: clamp(50 + 44 * Math.sin(a)), ring: 2 }; }); });
      }
    } else {
      const branches = {}; notes.forEach(n => { const b = segs(n.id)[0]; (branches[b] = branches[b] || []).push(n.id); });
      const keys = Object.keys(branches).sort((a, b) => +a - +b);
      keys.forEach((b, bi) => {
        const a = -Math.PI / 2 + bi * 2 * Math.PI / keys.length;
        const R = keys.length === 1 ? 0 : keys.length === 2 ? 26 : 34;
        const cx = 50 + R * Math.cos(a), cy = 50 + R * Math.sin(a);
        const members = branches[b].sort(cmpId), m = members.length - 1;
        const r = Math.min(keys.length > 2 ? 17 : 26, 9 + m * 1.6);
        members.forEach((id, k) => { if (k === 0) { pos[id] = { x: clamp(cx), y: clamp(cy), ring: 0 }; return; } const t = a + Math.PI + (k - 0.5) * 2 * Math.PI / m; pos[id] = { x: clamp(cx + r * Math.cos(t)), y: clamp(cy + r * 1.15 * Math.sin(t)), ring: 1 }; });
      });
    }
    const vis = edges.filter(e => pos[e.a] && pos[e.b]);
    const backs = {}; notes.forEach(n => n.links.forEach(l => { backs[l.to] = (backs[l.to] || 0) + 1; }));
    const island = id => !byId[id].links.some(l => byId[l.to]) && !backs[id];
    return { pos, edges: vis, island, count: Object.keys(pos).length };
  }

  // --- review ---
  function buildReview(notes, index) {
    const byId = {}; notes.forEach(n => { byId[n.id] = n; });
    const backs = {}; notes.forEach(n => n.links.forEach(l => { if (byId[l.to]) backs[l.to] = (backs[l.to] || 0) + 1; }));
    const noReason = []; notes.forEach(n => n.links.forEach((l, i) => { if (byId[l.to] && !l.reason.trim()) noReason.push({ from: n.id, to: l.to, i }); }));
    const islands = notes.filter(n => !n.links.some(l => byId[l.to]) && !backs[n.id]);
    const unreachable = notes.filter(n => !reachable(n.id, index));
    const unchecked = notes.filter(n => !n.ownWords || !n.oneIdea);
    const resurface = [...notes].sort((a, b) => (a.visited || 0) - (b.visited || 0)).slice(0, 3);
    const contradictions = openContradictions(notes);
    return { noReason, islands, unreachable, unchecked, resurface, contradictions, total: noReason.length + islands.length + unreachable.length + unchecked.length + contradictions.length };
  }
  // Contradicts links still open, one per pair. Resolved once some other note links to both sides.
  function openContradictions(notes) {
    const byId = {}; notes.forEach(n => { byId[n.id] = n; });
    const seen = {}, out = [];
    notes.forEach(n => n.links.forEach(l => {
      if (l.type !== 'contradicts' || !byId[l.to] || l.to === n.id) return;
      const k = [n.id, l.to].sort().join('|'); if (seen[k]) return; seen[k] = true;
      const resolved = notes.some(m => m.id !== n.id && m.id !== l.to && m.links.some(x => x.to === n.id) && m.links.some(x => x.to === l.to));
      if (!resolved) out.push({ from: n.id, to: l.to, reason: l.reason });
    }));
    return out;
  }

  // --- export ---
  const plain = b => (b || '').replace(/\[\[([0-9a-z]+)\]\]/g, '($1)');
  function boxMarkdown(d) {
    const live = d.notes.filter(n => !n.deleted).sort((a, b) => cmpId(a.id, b.id));
    const src = id => d.sources.find(s => s.id === id);
    let md = '# Slip-box\n\n';
    live.forEach(n => { md += `## ${n.id} ${n.title || 'Untitled'}\n\n${plain(n.body)}\n\n`; const s = src(n.source); if (s) md += `Source: ${s.author}, *${s.title}* (${s.year})${n.page ? ', p. ' + n.page : ''}\n\n`; if (n.links.length) md += n.links.map(l => `- → ${l.to}${l.reason ? ': ' + l.reason : ''}`).join('\n') + '\n\n'; });
    return md;
  }
  function projectMarkdown(p, d) {
    const byId = {}; d.notes.forEach(n => { byId[n.id] = n; });
    let md = `# ${p.title}\n\n`;
    p.items.forEach(it => { if (it.t === 'b') { if (it.text.trim()) md += `${it.text.trim()}\n\n`; return; } const n = byId[it.id]; if (!n || n.deleted) return; md += `## ${n.title}\n\n${plain(n.body)}\n\n`; });
    const cited = [...new Set(p.items.filter(i => i.t === 'n' && byId[i.id]).map(i => byId[i.id].source).filter(Boolean))].map(id => d.sources.find(s => s.id === id)).filter(Boolean);
    if (cited.length) md += '## References\n\n' + cited.map(s => `- ${s.author} (${s.year}). *${s.title}*.`).join('\n') + '\n';
    return md;
  }
  // Resolves to { ok, canceled }. In the desktop app this is a native Save dialog; in a plain browser, a download.
  const FILTERS = { 'application/json': [{ name: 'Slipbox backup', extensions: ['json'] }], 'text/markdown': [{ name: 'Markdown', extensions: ['md'] }] };
  async function download(name, text, mime) {
    if (typeof window !== 'undefined' && window.slipbox && window.slipbox.saveFile) {
      try { const r = await window.slipbox.saveFile(name, text, FILTERS[mime]); return { ok: !!r.ok, canceled: !!r.canceled }; } catch (e) { return { ok: false }; }
    }
    try { const blob = new Blob([text], { type: mime || 'text/plain' }); const url = URL.createObjectURL(blob); const a = document.createElement('a'); a.href = url; a.download = name; document.body.appendChild(a); a.click(); a.remove(); setTimeout(() => URL.revokeObjectURL(url), 1000); return { ok: true }; } catch (e) { return { ok: false }; }
  }

  const PROMPTS = [
    'What would someone who disagrees with this say?',
    'What does this explain that you couldn\'t explain before?',
    'Which note you already have does this contradict?',
    'If this is true, what follows from it?',
    'Where else have you seen the same pattern?'
  ];

  // A source's optional link. Empty text means no link (null). A missing scheme gets https://, a DOI
  // ("10.1000/xyz" or "doi:10.1000/xyz") becomes a doi.org link, and only http(s) addresses with a dotted
  // host are accepted (false). Same rules as normalizeSourceLink in ios/SlipboxCore (Rules.swift).
  const normalizeLink = raw => {
    let s = String(raw || '').trim();
    if (!s) return null;
    if (/^(doi:\s*)?10\.\d{4,9}\/\S+$/i.test(s)) s = 'https://doi.org/' + s.replace(/^doi:\s*/i, '');
    else if (!/^[a-z][a-z0-9+.-]*:(?!\d)/i.test(s)) s = 'https://' + s;
    return /^https?:\/\/[^\s/?#@]+\.[^\s/?#@.]+(?::\d+)?([/?#]\S*)?$/i.test(s) ? s : false;
  };
  const linkLabel = url => { try { return new URL(url).hostname.replace(/^www\./, ''); } catch (e) { return url; } };

  export const SB = { LINK_TYPES, openContradictions, normalizeLink, linkLabel, DAY, MIN, SEED, EMPTY, mk, segs, cmpId, parentOf, lineage, nextChild, isValidId, trunc, ago, clone, reachable, migrate, validateImport, connected, buildGraph, buildReview, boxMarkdown, projectMarkdown, download, plain, PROMPTS };

