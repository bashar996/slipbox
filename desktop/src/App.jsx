// Slipbox app logic. Ported from the design's Component (Smart Notes v2): state + view-model builders.
// Desktop changes: no accounts (one local slip-box saved to disk), native save dialogs, menu commands.
import React from 'react';
import { SB } from './core.js';
import { LT, LT_ORDER, ltLabel, NOTE_MIME, dragNote, hasNote } from './ui/linkTypes.js';
import { suggestLinks, notRelatedKey } from './suggest.js';
import { applyGraphFilter, defaultFilter, isActive as filterActive, edgeKind, EDGE_KINDS } from './graphFilter.js';
import { parseMyClippings, parseKindleNotebook, parseReadwiseExport, mergeBooks, importHighlights, knownQuotes, hasHighlight, quoteLine, normalizedQuote } from './highlights.js';
import { formatLine, formattedText, inlineLinkSuggestions, stripMarkers, S as FS } from './format.js';
import { Shell } from './ui/Shell.jsx';
import { getThemeSetting, setThemeSetting, watchSystemTheme, resolveTheme } from './theme.js';
import { Sync, syncConfigured, googleConfigured, friendly } from './sync/engine.js';

const LOCAL_KEY = 'slipbox.desktop.v1'; // fallback storage when running outside Electron (plain browser)
const blankProc = (fid, source) => ({ fid, title: '', body: '', parent: null, links: [], q: '', source: source || '' });
const GLYPH = { capture: 'compose', inbox: 'tray', note: 'box', search: 'search', more: 'menu' };
// "Not related" answers stay on this computer, as on the iPhone (UserDefaults there): pairs, one per line.
const NR_KEY = 'slipbox.notRelatedPairs';
const readNotRelated = () => { try { return new Set((localStorage.getItem(NR_KEY) || '').split('\n').filter(Boolean)); } catch (e) { return new Set(); } };
const writeNotRelated = set => { try { localStorage.setItem(NR_KEY, [...set].sort().join('\n')); } catch (e) { /* private mode */ } };
const SLIP_MIME = 'application/x-slipbox-slips';
// A small mark for where a slip came from (Siri, the share sheet, a book, this Mac…). Text marks, read as the origin.
// An icon name (ui/icons.jsx) for where a slip came from.
const originGlyph = o => { const t = (o || '').toLowerCase(); return /siri|voice/.test(t) ? 'mic' : /kindle|book|readwise|literature|pdf|highlight/.test(t) ? 'book' : /safari|web|share|article|link/.test(t) ? 'globe' : /desktop|mac|⌥space|capture/.test(t) ? 'desktop' : /mobile|iphone/.test(t) ? 'phone' : 'note'; };
const draftText = dr => !dr ? '' : [dr.parent != null ? `under ${dr.parent || 'new line'}` : '', (dr.links || []).length ? `↔ ${dr.links.join(', ')}` : ''].filter(Boolean).join(' · ');
const bridge = () => (typeof window !== 'undefined' && window.slipbox) || null;
const IS_MAC = typeof navigator !== 'undefined' && /Mac/.test(navigator.platform || navigator.userAgent);
const MOD = IS_MAC ? '⌘' : 'Ctrl ';
// macOS: the window has no title bar; the traffic lights sit on the app's own background in a 38px strip.
const TITLE_BAR = !!(bridge() && bridge().platform === 'darwin');

export default class App extends React.Component {
  state = { cloud: { checked: false, user: null, status: 'off', error: '', at: 0 }, acctForm: { mode: 'link', email: '', password: '', busy: '', sent: false, paste: '', info: '' }, theme: getThemeSetting(), dark: false, ready: false, profile: { name: '' }, d: null, prefs: { coach: 'strong' }, view: 'note', cur: null, editing: false, focus: false, cap: false, capText: '', proc: null, w: typeof window !== 'undefined' ? window.innerWidth : 1400, navOpen: false, q: 0, proj: null, lit: { src: '', text: '', page: '' }, srcDraft: { title: '', author: '', year: '', kind: 'Book', url: '', err: '' }, srcLink: null, termDraft: '', termErr: '', projDraft: '', pal: { open: false, q: '', sel: 0 }, graph: { mode: 'local', depth: 1, sel: null }, graphFilter: defaultFilter(), split: null, acct: false, settings: false, confirm: null, side: 'links', mapDepth: 1, notRelated: readNotRelated(), linkSheet: null, dragOver: false, beside: null, lastBeside: null, besideW: 0.5, resolving: null, inboxMode: 'process', slipSel: [], drafts: {}, sortOver: null, notePick: null, imp: null, toast: null, sync: 'synced', importErr: '', revTouched: {}, dataPath: '' };
  palRef = el => { if (el) setTimeout(() => el.focus(), 0); };
  capRef = el => { if (el) setTimeout(() => el.focus(), 0); };
  titleRef = el => { if (el && !el.value) setTimeout(() => el.focus(), 0); };
  litTopRef = el => { this._litTop = el; };

  componentDidMount() {
    this.boot();
    // dark comes from the setting, not the DOM: the DOM flips a frame later, inside the crossfade
    this._offTheme = watchSystemTheme(() => this.setState({ dark: resolveTheme(getThemeSetting()) === 'dark' }));
    this.setState({ dark: resolveTheme(this.state.theme) === 'dark' });
    this.onResize = () => this.setState({ w: window.innerWidth });
    this.onKey = e => this.handleKey(e);
    this.onUnload = () => this.flush(true);
    window.addEventListener('resize', this.onResize); window.addEventListener('keydown', this.onKey); window.addEventListener('beforeunload', this.onUnload);
    const b = bridge(); if (b && b.onMenu) this._offMenu = b.onMenu(cmd => this.menu(cmd));
    // Slips from ⌥Space, the Dock or the menu bar extra (D6), filed by the main process.
    if (b && b.onImportFile) this._offImport = b.onImportFile(f => { this.openImport(); this.importFiles([{ name: f.name, bytes: f.data }]); });
    if (b && b.onSlip) this._offSlip = b.onSlip(slip => { if (!this.state.d || this.state.d.fleeting.some(f => f.id === slip.id)) return; this.upd(d => { d.fleeting.unshift(slip); }); });
  }
  componentWillUnmount() { clearTimeout(this._sv); clearTimeout(this._tt); window.removeEventListener('resize', this.onResize); window.removeEventListener('keydown', this.onKey); window.removeEventListener('beforeunload', this.onUnload); if (this._offMenu) this._offMenu(); if (this._offSlip) this._offSlip(); if (this._offImport) this._offImport(); if (this._offTheme) this._offTheme(); }

  // --- storage ---------------------------------------------------------------
  async boot() {
    const b = bridge(); let res;
    if (b) { try { res = await b.load(); } catch (e) { res = { ok: false, error: e.message }; } }
    else { let data = null; try { data = JSON.parse(localStorage.getItem(LOCAL_KEY) || 'null'); } catch (e) {} res = { ok: true, data, userName: '' }; }
    if (!res.ok) { this._readOnly = true; this.setState({ ready: true, d: SB.EMPTY(), sync: 'error' }); this.toast(res.error || 'Couldn\'t open your slip-box.'); return; }
    this.loadBox(res.data, res.userName || 'there', res.dataPath || '');
    if (res.recovered) this.toast(res.recovered);
    this.startSync();
  }
  loadBox(v, fallbackName, dataPath) {
    let d, cur = null, view = 'note', prefs = { coach: 'strong' }, profile = { name: fallbackName };
    if (v && v.d) { d = SB.migrate(v.d); cur = v.cur; view = v.view || 'note'; prefs = Object.assign(prefs, v.prefs || {}); profile = Object.assign(profile, v.profile || {}); } else d = SB.EMPTY();
    const live = d.notes.filter(n => !n.deleted).sort((a, b) => SB.cmpId(a.id, b.id));
    if (!live.some(n => n.id === cur)) cur = live[0] ? live[0].id : null;
    if (view === 'capture' && window.innerWidth >= 640) view = 'note';
    if (!v && window.innerWidth < 640) view = 'capture';
    this._last = null;
    this.setState({ ready: true, d, cur, view, prefs, profile, dataPath: dataPath || this.state.dataPath, proc: null, editing: false, focus: false, proj: d.projects[0] ? d.projects[0].id : null, sync: 'synced', acct: false, settings: false });
  }
  loadSample() {
    const d = SB.SEED(), now = Date.now(), n = d.notes.find(x => x.id === '2a1'); if (n) n.visited = now;
    this.setState({ d, cur: '2a1', view: 'note', proc: null, proj: d.projects[0].id, editing: false, focus: false, confirm: null, settings: false });
    this.toast('Loaded the sample slip-box: notes on cognitive diversity and design process.');
  }
  // --- sync (Firebase) --------------------------------------------------------
  startSync() {
    if (!syncConfigured || this.sync || this._readOnly) return;
    this.sync = new Sync({
      getBox: () => this.state.d,
      // A box changed elsewhere: take it, keeping the open note if it still exists.
      setBox: (d, renamed) => {
        this.setState(st => { const live = d.notes.filter(n => !n.deleted).sort((a, b) => SB.cmpId(a.id, b.id)); const moved = renamed.find(([from]) => from === st.cur); const cur = moved ? moved[1] : live.some(n => n.id === st.cur) ? st.cur : (live[0] ? live[0].id : null); return { d, cur }; });
        renamed.forEach(([from, to]) => this.toast(`Two computers filed ${from} at once. This one's note is now ${to}.`));
      },
      onState: patch => this.setState(st => ({ cloud: Object.assign({}, st.cloud, patch) }))
    });
    this.sync.start();
    const pending = this.sync.pendingEmail();
    if (pending) this.setState(st => ({ acctForm: Object.assign({}, st.acctForm, { email: pending, sent: true }) }));
  }
  setAcct(patch) { this.setState(st => ({ acctForm: Object.assign({}, st.acctForm, patch) })); }
  // Runs a sign-in step with a busy flag and the error shown in the form.
  async acctRun(busy, fn, ok) {
    this.setAcct({ busy, info: '' }); this.setState(st => ({ cloud: Object.assign({}, st.cloud, { error: '' }) }));
    try { await fn(); this.setAcct(Object.assign({ busy: '' }, ok || {})); }
    catch (e) { this.setAcct({ busy: '' }); this.setState(st => ({ cloud: Object.assign({}, st.cloud, { error: friendly(e) }) })); }
  }
  async signOutSync() {
    await this.sync.signOut();
    this.setAcct({ password: '', sent: false, paste: '', info: '' });
    this.toast('Signed out. Your notes stay on this computer.');
  }
  snapshot() { const s = this.state; return JSON.stringify({ app: 'slipbox', version: 2, d: s.d, cur: s.cur, view: s.view, prefs: s.prefs, profile: s.profile }); }
  componentDidUpdate() {
    const s = this.state; if (!s.ready || !s.d || this._readOnly) return;
    const l = this._last;
    if (l && l.d === s.d && l.cur === s.cur && l.view === s.view && l.prefs === s.prefs && l.profile === s.profile) return;
    this._last = { d: s.d, cur: s.cur, view: s.view, prefs: s.prefs, profile: s.profile };
    if (!l) return;
    if (l.d !== s.d && this.sync) this.sync.schedule(s.d);
    this._dirty = true;
    if (s.sync !== 'saving') this.setState({ sync: 'saving' });
    clearTimeout(this._sv); this._sv = setTimeout(() => this.flush(false), 350);
  }
  async flush(sync) {
    if (!this._dirty || !this.state.d || this._readOnly) return;
    clearTimeout(this._sv); this._dirty = false;
    const json = this.snapshot(), b = bridge(); let res;
    try {
      if (b) res = sync ? b.saveSync(json) : await b.save(json);
      else { localStorage.setItem(LOCAL_KEY, json); res = { ok: true }; }
    } catch (e) { res = { ok: false, error: e.message }; }
    if (sync) return;
    if (res && res.ok) { if (!this._dirty) this.setState({ sync: 'synced' }); }
    else { this._dirty = true; this.setState({ sync: 'error' }); }
  }

  menu(cmd) {
    const s = this.state; if (!s.ready || !s.d) return;
    if (cmd === 'capture') this.openCap();
    else if (cmd === 'search') this.setState({ pal: { open: true, q: '', sel: 0 }, navOpen: false, acct: false });
    else if (cmd === 'backup') this.exportJson();
    else if (cmd === 'exportMd') this.exportMd();
    else if (cmd === 'settings') this.setState({ settings: true, acct: false, navOpen: false, importErr: '' });
    else if (cmd === 'sidebar') { if (s.w >= 900) this.toggleSide(); else this.setState({ navOpen: !s.navOpen }); }
    else if (cmd === 'focus') { if (s.view === 'note' && s.cur) this.setFocus(); }
    else if (cmd.startsWith('open:')) { const id = cmd.slice(5); if (s.d.notes.some(n => n.id === id && !n.deleted)) this.go(id); }
    else if (cmd === 'inbox') this.nav({ view: 'inbox' });
    else if (cmd === 'importHighlights') this.openImport();
    else if (cmd.startsWith('toast:')) this.toast(cmd.slice(6));
    else if (cmd.startsWith('fmt:')) { const ed = this._ed; if (ed && ed.root && document.activeElement === ed.root) ed.format(cmd.slice(4)); }
  }
  handleKey(e) {
    const s = this.state; if (!s.ready || !s.d) return;
    const tag = e.target && e.target.tagName, typing = tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT' || !!(e.target && e.target.isContentEditable);
    if ((e.metaKey || e.ctrlKey) && (e.key === 'k' || e.key === 'K')) { e.preventDefault(); this.setState(st => ({ pal: { open: !st.pal.open, q: '', sel: 0 } })); return; }
    if (e.key === 'Escape') {
      if (s.pal.open) return this.setState({ pal: { open: false, q: '', sel: 0 } });
      if (s.confirm) return this.setState({ confirm: null });
      if (s.linkSheet) return this.setState({ linkSheet: null });
      if (s.notePick) return this.setState({ notePick: null });
      if (s.imp) return this.setState({ imp: null });
      if (s.split) return this.setState({ split: null });
      if (s.cap) return this.setState({ cap: false });
      if (s.settings) return this.setState({ settings: false });
      if (s.acct) return this.setState({ acct: false });
      if (s.navOpen) return this.setState({ navOpen: false });
      if (s.resolving != null && s.view === 'note') return this.setState({ resolving: null });
      if (s.beside && s.view === 'note') return this.closeBeside();
      if (s.focus) return this.setFocus(false);
      return;
    }
    if (typing || e.metaKey || e.ctrlKey || e.altKey || s.pal.open || s.cap || s.confirm || s.linkSheet || s.notePick || s.imp || s.split || s.settings) return;
    if (e.key === 'n' || e.key === 'N') { e.preventDefault(); this.openCap(); }
    else if (e.key === '[' && s.w >= 900) { e.preventDefault(); this.toggleSide(); }
    else if (e.key === '/') { e.preventDefault(); this.setState({ pal: { open: true, q: '', sel: 0 } }); }
    else if ((e.key === 'f' || e.key === 'F') && s.view === 'note' && s.cur) { e.preventDefault(); this.setFocus(); }
  }
  // Navigation is a plain state change; the views animate themselves in with light CSS (see Shell).
  // (The design used View Transitions, which snapshot the blurred glass panels and stutter.)
  vt(patch) { this.setState(patch); }
  // Theme: 'system' | 'light' | 'dark' (per browser, see theme.js). The quick toggles pick the opposite of what's showing.
  setTheme(t) { setThemeSetting(t); this.setState({ theme: t, dark: resolveTheme(t) === 'dark' }); }
  toggleDark() { this.setTheme(this.state.dark ? 'light' : 'dark'); }
  toggleSide() { this.vt(st => ({ prefs: Object.assign({}, st.prefs, { sideCollapsed: !st.prefs.sideCollapsed }), acct: false })); }
  setFocus(v) { this.vt(st => ({ focus: typeof v === 'boolean' ? v : !st.focus })); }
  toast(msg, label, fn) { clearTimeout(this._tt); this.setState({ toast: { msg, label: label || '', fn: fn || null } }); this._tt = setTimeout(() => this.setState({ toast: null }), 5200); }
  upd(fn) { this.setState(s => { const d = SB.clone(s.d); fn(d); return { d }; }); }
  updNote(id, fn) { this.upd(d => { const n = d.notes.find(x => x.id === id); if (n) { fn(n); n.edited = Date.now(); } }); }
  nav(patch) {
    this.vt(s => {
      let d = s.d; const out = Object.assign({ navOpen: false, acct: false }, patch);
      if (patch.view && patch.view !== 'note') out.focus = false;
      if (patch.view && patch.view !== 'review') out.revTouched = {};
      if (s.view === 'note' && s.cur && !(patch.view === 'note' && patch.cur === s.cur)) { const n = d.notes.find(x => x.id === s.cur); if (n && !n.deleted && !n.title.trim() && !n.body.trim() && !n.links.length) { d = SB.clone(d); d.notes = d.notes.filter(x => x.id !== s.cur); } }
      if (patch.view === 'note' && patch.cur) { if (d === s.d) d = SB.clone(d); const t = d.notes.find(x => x.id === patch.cur); if (t) t.visited = Date.now(); }
      if (d !== s.d) out.d = d;
      if (patch.view === 'inbox' && !('proc' in patch) && !s.proc && s.w >= 1180 && d.fleeting.length) out.proc = this.procFor(d.fleeting[0].id);
      return out;
    });
  }
  go(id) { this.nav({ view: 'note', cur: id, editing: false }); }
  openCap() { if (this.state.w < 640) this.nav({ view: 'capture' }); else this.setState({ cap: true, capText: '', navOpen: false, acct: false }); }
  saveCap() {
    const t = this.state.capText.trim();
    if (!t) { this.setState({ cap: false }); return; }
    this.upd(d => { d.fleeting.unshift({ id: 'f' + Date.now(), text: t, origin: 'Desktop', ts: Date.now() }); });
    this.setState({ cap: false, capText: '' }); this.toast('Saved to inbox. Process it within a day or two.');
  }
  create(id, extra) {
    this.setState(s => {
      const d = SB.clone(s.d);
      if (s.view === 'note' && s.cur) { const n = d.notes.find(x => x.id === s.cur); if (n && !n.deleted && !n.title.trim() && !n.body.trim() && !n.links.length) d.notes = d.notes.filter(x => x.id !== s.cur); }
      if (d.notes.some(x => x.id === id)) id = SB.nextChild(SB.parentOf(id), d.notes);
      const now = Date.now(); d.notes.push(SB.mk(Object.assign({ id, created: now, edited: now, visited: now }, extra || {})));
      return { d, view: 'note', cur: id, editing: true, navOpen: false, acct: false };
    });
  }
  finishEdit(id) {
    this.updNote(id, n => { const live = this.state.d.notes.filter(x => !x.deleted); [...(n.body || '').matchAll(/\[\[([0-9a-z]+)\]\]/g)].map(m => m[1]).forEach(t => { if (t !== n.id && live.some(x => x.id === t) && !n.links.some(l => l.to === t)) n.links.push({ to: t, reason: '' }); }); delete n.prompt; n.title = n.title.trim(); });
    this.setState({ editing: false });
  }
  random() { const live = this.state.d.notes.filter(n => !n.deleted && n.id !== this.state.cur); if (!live.length) { this.toast('You need a few more notes for that.'); return; } this.go(live[Math.floor(Math.random() * live.length)].id); }
  // "Why are they linked?" The one way a link is made by drag, menu or picker: reason first, type optional.
  openLinkSheet(from, to) {
    const d = this.state.d, n = d.notes.find(x => x.id === from && !x.deleted);
    if (!n || !to || to === from || !d.notes.some(x => x.id === to && !x.deleted)) return;
    const l = n.links.find(x => x.to === to);
    this.setState({ linkSheet: { from, to, reason: l ? l.reason : '', type: (l && l.type) || '', exists: !!l }, dragOver: false });
  }
  saveLinkSheet() {
    const ls = this.state.linkSheet; if (!ls || !ls.reason.trim()) return;
    this.updNote(ls.from, x => { let l = x.links.find(y => y.to === ls.to); if (!l) { l = { to: ls.to, reason: '' }; x.links.push(l); } l.reason = ls.reason.trim(); if (SB.LINK_TYPES.includes(ls.type)) l.type = ls.type; else delete l.type; });
    this.setState({ linkSheet: null });
    this.toast(ls.exists ? `Updated the link to ${ls.to}.` : `Linked ${ls.from} → ${ls.to}.`);
  }
  // Right-click on a note anywhere (sidebar, map): the menu twin of dragging it onto the side panel.
  async noteMenu(e, id) {
    const b = bridge(); if (!b || !b.popupMenu) return;
    e.preventDefault();
    const s = this.state, cur = s.view === 'note' && s.cur && s.cur !== id ? s.cur : null;
    const items = [{ id: 'open', label: `Open ${id}` }];
    if (cur) items.push({ id: 'beside', label: `Open ${id} Beside ${cur}` });
    items.push({ separator: true }, { id: 'link', label: cur ? `Link ${cur} to ${id}…` : 'Link to…', enabled: !!cur });
    const pick = await b.popupMenu(items);
    if (pick === 'open') this.go(id);
    else if (pick === 'link' && cur) this.openLinkSheet(cur, id);
    else if (pick === 'beside' && cur) this.openBeside(id);
  }
  askDelete(n, kids, backs) {
    const bits = []; if (kids) bits.push(`${kids} note${kids > 1 ? 's follow' : ' follows'} it in the sequence`); if (backs) bits.push(`${backs} note${backs > 1 ? 's link' : ' links'} to it`);
    this.setState({ confirm: { title: `Delete ${n.id}?`, body: (bits.length ? bits.join(' and ') + '. ' : '') + `The ID ${n.id} stays reserved so the sequence never shifts; links to it will show as deleted.`, ok: 'Delete note', danger: true, run: () => this.doDelete(n.id) } });
  }
  doDelete(id) {
    this.setState(s => { const d = SB.clone(s.d); const n = d.notes.find(x => x.id === id); if (n) { n.deleted = true; n.deletedAt = Date.now(); } const live = d.notes.filter(x => !x.deleted).sort((a, b) => SB.cmpId(a.id, b.id)); const p = live.find(x => x.id === SB.parentOf(id)) || live[0]; return { d, cur: p ? p.id : null, confirm: null, editing: false, focus: false }; });
    this.toast(`Deleted ${id}.`, 'Undo', () => { this.upd(d => { const n = d.notes.find(x => x.id === id); if (n) { delete n.deleted; delete n.deletedAt; } }); this.go(id); });
  }
  openSplit(n) {
    const ps = (n.body || '').split(/\n\s*\n/).filter(x => x.trim());
    const a = ps.length > 1 ? ps.slice(0, -1).join('\n\n') : (n.body || ''), b = ps.length > 1 ? ps[ps.length - 1] : '';
    this.setState({ split: { id: n.id, newId: SB.nextChild(n.id, this.state.d.notes), a, b, title: '' } });
  }
  doSplit() {
    const sp = this.state.split; if (!sp || !sp.b.trim() || !sp.title.trim()) return;
    this.upd(d => { const n = d.notes.find(x => x.id === sp.id); n.body = sp.a.trim(); n.oneIdea = true; n.edited = Date.now(); const id = SB.nextChild(sp.id, d.notes); const now = Date.now(); d.notes.push(SB.mk({ id, title: sp.title.trim(), body: sp.b.trim(), source: n.source, page: n.page, ownWords: n.ownWords, oneIdea: true, links: [{ to: sp.id, reason: `Split from ${sp.id}.` }], created: now, edited: now, visited: now })); });
    const newId = sp.newId; this.setState({ split: null }); this.toast(`Split into ${sp.id} and ${newId}.`, `Open ${newId}`, () => this.go(newId));
  }
  async saveOut(name, text, mime, okMsg) {
    const r = await SB.download(name, text, mime);
    if (r.canceled) return;
    this.toast(r.ok ? okMsg : 'Couldn\'t save the file. Try another folder.');
  }
  exportJson() { this.setState({ acct: false }); this.saveOut(`slipbox-${new Date().toISOString().slice(0, 10)}.json`, JSON.stringify({ app: 'slipbox', version: 2, exportedAt: new Date().toISOString(), d: this.state.d }, null, 2), 'application/json', 'Backup saved.'); }
  exportMd() { this.saveOut('slipbox.md', SB.boxMarkdown(this.state.d), 'text/markdown', 'Markdown saved.'); }
  importFile(e) {
    const f = e.target.files && e.target.files[0]; e.target.value = ''; if (!f) return;
    if (f.size > 10 * 1024 * 1024) { this.setState({ importErr: 'That file is over 10 MB. Is it the right one?' }); return; }
    const r = new FileReader();
    r.onload = () => { let obj; try { obj = JSON.parse(r.result); } catch (err) { this.setState({ importErr: 'That file isn\'t valid JSON.' }); return; } const res = SB.validateImport(obj); if (res.error) { this.setState({ importErr: res.error }); return; } const cnt = res.d.notes.filter(n => !n.deleted).length; this.setState({ importErr: '', confirm: { title: 'Replace your slip-box?', body: `This replaces everything with ${cnt} notes, ${res.d.fleeting.length} slips and ${res.d.sources.length} sources from ${f.name}. Download a backup first if you're unsure.`, ok: 'Replace', danger: true, run: () => { const live = res.d.notes.filter(n => !n.deleted).sort((a, b) => SB.cmpId(a.id, b.id)); this.setState({ d: res.d, cur: live[0] ? live[0].id : null, proj: res.d.projects[0] ? res.d.projects[0].id : null, proc: null, confirm: null, settings: false, view: 'note' }); this.toast('Imported.'); } } }); };
    r.onerror = () => this.setState({ importErr: 'Couldn\'t read that file.' });
    r.readAsText(f);
  }

  // Reading view: paragraphs, then lines, each read by format.js (same rules as the editor and the iPhone).
  // A click on a [[link]] opens it; ⌘-click (Ctrl-click elsewhere) opens it beside this note.
  parasOf(n, byId, follow) {
    const CLS = [[FS.bold, 'b'], [FS.italic, 'i'], [FS.strike, 's'], [FS.mark, 'm'], [FS.code, 'c']];
    return (n.body || '').split(/\n\s*\n/).filter(x => x.trim()).map(par => ({ lines: par.split('\n').map(line => {
      const f = formatLine(line);
      const kind = f.kind === 'heading' ? `k-h h${f.level}` : f.kind === 'task' ? (f.done ? 'k-task k-done' : 'k-task') : f.kind === 'bullet' ? 'k-li' : f.kind === 'quote' ? 'k-q' : '';
      const segs = formattedText(f, line).map(r => {
        const cls = CLS.filter(([b]) => r.style & b).map(([, c]) => c).join(' ');
        if (!r.link) return { isText: true, isLink: false, isBroken: false, text: r.text, cls };
        const ok = !!byId[r.link];
        return { isText: false, isLink: ok, isBroken: !ok, id: r.link, cls, tip: ok ? byId[r.link].title + (follow ? '' : `  (${IS_MAC ? '⌘' : 'Ctrl'}-click to open beside)`) : 'No note with this ID', go: e => { e.stopPropagation(); if (!ok) return; if (follow) follow(r.link, e); else this.follow(r.link, e); } };
      });
      return { cls: 'rl ' + kind, task: f.kind === 'task', done: !!f.done, segs };
    }) }));
  }
  // Click opens; ⌘-click opens beside the current note (D4).
  follow(id, e) { if (e && (e.metaKey || e.ctrlKey) && this.state.view === 'note' && this.state.cur && id !== this.state.cur) this.openBeside(id); else this.go(id); }
  openBeside(id) { const s = this.state; if (!s.cur || id === s.cur) return; this.setState({ view: 'note', beside: id, lastBeside: id, resolving: null }); }
  closeBeside() { this.setState({ beside: null, resolving: null }); }
  // The split (D4): the other note beside this one, and a face-off when they contradict each other.
  vBeside(s, n, notes, byId) {
    const T = SB.trunc, b = s.beside && s.beside !== n.id ? byId[s.beside] : null;
    const firstLink = n.links.find(l => byId[l.to] && l.to !== n.id);
    const linkedWith = id => n.links.some(l => l.to === id) || (byId[id] && byId[id].links.some(l => l.to === n.id));
    const cand = (s.lastBeside && s.lastBeside !== n.id && byId[s.lastBeside] && linkedWith(s.lastBeside)) ? s.lastBeside : firstLink ? firstLink.to : null;
    const layout = [{ key: 'single', label: 'Single', on: !b, pick: () => this.closeBeside(), enabled: true }, { key: 'split', label: 'Split', on: !!b, pick: () => { if (!b && cand) this.openBeside(cand); }, enabled: !!(b || cand) }];
    if (!b) return { beside: null, layout };
    const ab = n.links.find(l => l.to === b.id), ba = b.links.find(l => l.to === n.id);
    const link = (ab && ab.type === 'contradicts') ? ab : (ba && ba.type === 'contradicts') ? ba : ab || ba || null;
    const contra = !!link && link.type === 'contradicts';
    const open = contra && SB.openContradictions(notes).some(c => [c.from, c.to].sort().join('|') === [n.id, b.id].sort().join('|'));
    const newId = SB.nextChild(n.id, this.state.d.notes);
    const w = s.besideW || 0.5;
    const nudge = dv => this.setState(st => ({ besideW: Math.max(.25, Math.min(.75, Math.round(((st.besideW || .5) + dv) * 100) / 100)) }));
    return { layout, beside: {
      id: b.id, title: (b.title || '').trim() || 'Untitled', paras: this.parasOf(b, byId, (id, e) => { if (id === n.id) return; if (e && (e.metaKey || e.ctrlKey)) this.go(id); else this.openBeside(id); }),
      hasReason: !!(link && link.reason.trim()), reason: link ? link.reason : '', typeLabel: link ? ltLabel(link.type) : '', contra, open, resolved: contra && !open,
      w, cols: `minmax(0,${w}fr) 12px minmax(0,${1 - w}fr)`,
      onDivider: e => { const grid = e.currentTarget.parentElement, a = grid.children[0].getBoundingClientRect(), c = grid.children[2].getBoundingClientRect(); e.currentTarget.setPointerCapture(e.pointerId); const move = ev => this.setState({ besideW: Math.max(.25, Math.min(.75, (ev.clientX - a.left) / (c.right - a.left))) }); const up = () => { window.removeEventListener('pointermove', move); window.removeEventListener('pointerup', up); }; window.addEventListener('pointermove', move); window.addEventListener('pointerup', up); },
      onDividerKey: e => { if (e.key === 'ArrowLeft') { e.preventDefault(); nudge(-.05); } else if (e.key === 'ArrowRight') { e.preventDefault(); nudge(.05); } else if (e.key === 'Home') { e.preventDefault(); this.setState({ besideW: .5 }); } },
      swap: () => { const cur = n.id; this.go(b.id); this.setState({ beside: cur, lastBeside: cur }); },
      close: () => this.closeBeside(),
      stillOpen: () => { this.closeBeside(); this.toast('Left open. It stays in Review under Open contradictions.'); },
      resolving: s.resolving != null, resolution: s.resolving || '', newId, canFile: !!(s.resolving || '').trim(),
      startResolve: () => this.setState({ resolving: '' }), cancelResolve: () => this.setState({ resolving: null }),
      onResolution: e => this.setState({ resolving: e.target.value }),
      onResolveKey: e => { if (e.key === 'Enter' && (e.metaKey || e.ctrlKey)) { e.preventDefault(); this.resolveFaceOff(n.id, b.id); } },
      file: () => this.resolveFaceOff(n.id, b.id)
    } };
  }
  // Files the resolution after the first note, linked to both, and opens it to explain (as FaceOff.swift).
  resolveFaceOff(a, b) {
    const title = (this.state.resolving || '').trim(); if (!title) return;
    const id = SB.nextChild(a, this.state.d.notes), why = `Resolves the contradiction between ${a} and ${b}.`;
    this.upd(d => { const now = Date.now(); d.notes.push(SB.mk({ id, title, links: [{ to: a, reason: why }, { to: b, reason: why }], created: now, edited: now, visited: now })); });
    this.setState({ beside: null, resolving: null });
    this.nav({ view: 'note', cur: id, editing: true });
    this.toast(`Filed as ${id}. Explain it in your own words.`);
  }
  // The side panel's switcher (D3): Links | Map | Suggested.
  vSide(s, n, notes, byId) {
    const T = SB.trunc;
    const sugg = suggestLinks(n.id, notes, s.notRelated);
    const tabs = [['links', 'Links'], ['map', 'Map'], ['suggested', sugg.length ? `Suggested · ${sugg.length}` : 'Suggested']].map(([k, label]) => ({ key: k, label, on: s.side === k, pick: () => this.setState({ side: k }) }));
    const sideKey = e => { const ks = ['links', 'map', 'suggested'], i = ks.indexOf(s.side); const j = e.key === 'ArrowRight' ? i + 1 : e.key === 'ArrowLeft' ? i - 1 : -9; if (j < -1) return; e.preventDefault(); const k = ks[(j + 3) % 3]; this.setState({ side: k }, () => { const b = document.querySelector(`[data-side="${k}"]`); if (b) b.focus(); }); };
    let map = null;
    if (s.side === 'map') {
      const gr = SB.buildGraph(notes, 'local', n.id, s.mapDepth);
      const nodes = Object.entries(gr.pos).map(([id, p]) => ({ id, x: p.x, y: p.y, center: id === n.id, ring: p.ring, title: T(byId[id].title, 60), go: e => this.openFromMap(e, id), menu: e => this.noteMenu(e, id) }));
      const edges = gr.edges.map((e, i) => { const a = gr.pos[e.a], b = gr.pos[e.b], lt = e.type === 'link' && LT[e.linkType]; return { key: i, x1: a.x, y1: a.y, x2: b.x, y2: b.y, color: e.type === 'seq' ? 'var(--graph-seq)' : lt ? lt.color : 'var(--edge)', opacity: lt ? .9 : 1, dash: e.type === 'seq' ? '' : lt ? lt.dash : '2 4', width: lt ? 2 : 1.4 }; });
      const present = new Set(gr.edges.filter(e => e.type === 'link' && e.linkType).map(e => e.linkType));
      const legend = LT_ORDER.filter(t => present.has(t)).map(t => ({ key: t, label: LT[t].label, color: LT[t].color, line: LT[t].line }));
      if (gr.edges.some(e => e.type === 'link' && !e.linkType)) legend.push({ key: 'plain', label: 'Link', color: 'var(--edge)', line: 'dotted' });
      if (gr.edges.some(e => e.type === 'seq')) legend.push({ key: 'seq', label: 'Sequence', color: 'var(--graph-seq)', line: 'solid' });
      map = { nodes, edges, legend, lonely: gr.count === 1, depths: [1, 2].map(k => ({ key: k, label: k === 1 ? '1 step' : '2 steps', on: s.mapDepth === k, pick: () => this.setState({ mapDepth: k }) })) };
    }
    const suggested = sugg.filter(x => byId[x.id]).map(x => ({ id: x.id, title: T(byId[x.id].title, 70) || 'Untitled', shared: x.shared, strength: x.strength, bars: [1, 2, 3].map(i => ({ key: i, on: i <= x.strength, h: 5 + i * 3 })),
      go: () => this.go(x.id), link: () => this.openLinkSheet(n.id, x.id),
      dismiss: () => { const k = notRelatedKey(n.id, x.id); const nr = new Set(this.state.notRelated); nr.add(k); writeNotRelated(nr); this.setState({ notRelated: nr }); this.toast(`Won't suggest ${x.id} for ${n.id} again.`, 'Undo', () => { const r = new Set(this.state.notRelated); r.delete(k); writeNotRelated(r); this.setState({ notRelated: r }); }); } }));
    const linkedIds = [...new Set(n.links.map(l => l.to).concat(notes.filter(x => x.links.some(l => l.to === n.id)).map(x => x.id)))].filter(i => byId[i]).sort(SB.cmpId);
    return { sideTabs: tabs, sideKey, side: s.side, map, suggested, noSuggested: !suggested.length, linked: linkedIds.map(i => ({ id: i, title: T(byId[i].title, 60), go: () => this.go(i) })) };
  }
  // A dot on the map opens its note; D4 makes ⌘-click open it beside this one.
  openFromMap(e, id) { this.follow(id, e); }
  vNote(s, d, notes, all, byId, curId, focus, L) {
    const T = SB.trunc, n = byId[curId];
    if (!n) return { N: { has: false, empty: true, start: () => this.create('1'), capture: () => this.openCap(), read: () => this.nav({ view: d.sources.length ? 'lit' : 'sources' }), process: () => this.nav({ view: 'inbox' }), hasInbox: d.fleeting.length > 0, inboxText: `${d.fleeting.length} slip${d.fleeting.length === 1 ? '' : 's'} waiting in your inbox`, canSample: !all.length && !d.fleeting.length && !d.sources.length, sample: () => this.loadSample() } };
    const editing = s.editing || (!n.title && !n.body);
    const crumbs = SB.lineage(n.id).slice(1).reverse().filter(id => byId[id]).map(id => ({ id, short: T(byId[id].title, 22), go: () => this.go(id) }));
    const paras = this.parasOf(n, byId);
    const src = d.sources.find(x => x.id === n.source);
    const real = n.links.filter(l => byId[l.to]).length, missing = n.links.filter(l => byId[l.to] && !l.reason.trim()).length;
    const reach = SB.reachable(n.id, d.index);
    const raw = [
      { label: 'Written in your own words', done: !!n.ownWords, toggle: () => this.updNote(n.id, x => { x.ownWords = !x.ownWords; }), sub: 'Tick when it isn\'t a paraphrase of the source' },
      { label: 'One idea only', done: !!n.oneIdea, toggle: () => this.updNote(n.id, x => { x.oneIdea = !x.oneIdea; }), sub: 'If you wrote "and also", split it', action: 'Split it', act: () => this.openSplit(n) },
      { label: 'Linked to at least one note', done: real > 0, sub: 'Add a link in the side panel' },
      { label: 'Every link says why', done: real > 0 && missing === 0, sub: missing ? `${missing} link${missing > 1 ? 's' : ''} without a reason` : 'Add a link first' },
      { label: 'Reachable from the index', done: reach, sub: 'Add it, or a note above it, to an index entry' }
    ];
    const checks = raw.map(c => ({ label: c.label, mark: c.done ? '✓' : '', boxBg: c.done ? 'var(--ink)' : 'transparent', boxBorder: c.done ? 'var(--ink)' : (c.toggle ? 'var(--muted)' : 'var(--accent)'), hasSub: !c.done, sub: c.sub, subColor: c.toggle ? 'var(--muted)' : 'var(--accent)', cursor: c.toggle ? 'pointer' : 'default', onClick: c.toggle || (() => {}), hasAction: !c.done && !!c.act, actionLabel: c.action || '', onAction: e => { e.stopPropagation(); if (c.act) c.act(); } }));
    const doneCount = raw.filter(c => c.done).length;
    const continueId = SB.nextChild(n.id, all);
    const kids = notes.filter(x => SB.parentOf(x.id) === n.id), sibs = notes.filter(x => x.id !== '' && SB.parentOf(x.id) === SB.parentOf(n.id)), si = sibs.findIndex(x => x.id === n.id);
    const seq = []; const par = byId[SB.parentOf(n.id)];
    if (par) seq.push({ arrow: 'up', id: par.id, title: T(par.title, 52), go: () => this.go(par.id) });
    kids.forEach(k => seq.push({ arrow: 'turn', id: k.id, title: T(k.title, 52), go: () => this.go(k.id) }));
    const nx = sibs[si + 1]; if (nx) seq.push({ arrow: 'down', id: nx.id, title: T(nx.title, 52), go: () => this.go(nx.id) });
    const backs = notes.filter(x => x.links.some(l => l.to === n.id)).map(x => { const r = x.links.find(l => l.to === n.id).reason; return { id: x.id, title: T(x.title, 46), reason: r, hasReason: !!r, go: () => this.go(x.id) }; });
    const coach = s.prefs.coach, prompt = SB.PROMPTS[s.q % SB.PROMPTS.length];
    return { N: {
      has: true, empty: false, id: n.id, title: n.title, body: n.body, source: n.source || '', page: n.page || '', titleRef: this.titleRef,
      titleShown: (n.title || '').trim() || 'Untitled', editing, reading: !editing, focus, notFocus: !focus,
      editLabel: editing ? 'Done' : 'Edit', editBg: editing ? 'var(--ink)' : 'transparent', editColor: editing ? 'var(--paper)' : 'var(--ink)',
      toggleEdit: () => editing ? this.finishEdit(n.id) : this.setState({ editing: true }), startEdit: () => this.setState({ editing: true }),
      focusLabel: focus ? 'Exit focus' : 'Focus', toggleFocus: () => this.setFocus(!focus),
      onTitle: e => { const v = e.target.value.replace(/\n/g, ' '); this.updNote(n.id, x => { x.title = v; }); },
      setBody: v => this.updNote(n.id, x => { x.body = v; }),
      edApi: ed => { this._ed = ed; },
      edFocus: on => { const b = bridge(); if (b && b.setFormatMenu) b.setFormatMenu(on); },
      suggest: q => inlineLinkSuggestions(q, notes, n.id).map(id => ({ id, title: T(byId[id].title, 60) })),
      newLinked: title => { const id = SB.nextChild(n.id, this.state.d.notes); const now = Date.now(); this.upd(dd => { dd.notes.push(SB.mk({ id, title: title.trim(), created: now, edited: now, visited: now })); }); this.toast(`Created ${id}. It's in the sequence for later.`, `Open ${id}`, () => this.go(id)); return id; },
      onSource: e => { const v = e.target.value; this.updNote(n.id, x => { x.source = v; }); },
      onPage: e => { const v = e.target.value; this.updNote(n.id, x => { x.page = v; }); },
      hasPrompt: !!n.prompt && editing, prompt: n.prompt || '',
      crumbs, paras, noBody: !paras.length && !editing, ago: 'Edited ' + SB.ago(n.edited || Date.now()),
      hasSource: !!src, srcAuthor: src ? src.author : '', srcTitle: src ? src.title : '', srcYear: src ? src.year : '', srcPage: n.page ? `, p. ${n.page}` : '',
      checks, doneCount, doneText: `${doneCount}/5`, checkTitle: doneCount === 5 ? 'Filed. This note can stand on its own.' : 'Before you file it',
      showChecks: coach !== 'off' && !focus, showPrompt: coach === 'strong' && !focus, showPill: focus && coach !== 'off',
      prompt2: prompt, nextPrompt: () => this.setState({ q: s.q + 1 }), continueId,
      answer: () => this.create(continueId, { prompt: `${prompt} (on ${n.id})` }), continueNote: () => this.create(continueId),
      seq, hasSeq: seq.length > 0,
      linkCount: n.links.length,
      links: n.links.map((l, i) => { const t = byId[l.to]; const gone = !t; const lt = LT[l.type]; return { id: l.to, type: l.type || '', typeLabel: ltLabel(l.type), typeColor: lt ? lt.color : 'var(--faint)', edge: lt ? lt.color : 'transparent', setType: e => { const v = e.target.value; this.updNote(n.id, x => { if (SB.LINK_TYPES.includes(v)) x.links[i].type = v; else delete x.links[i].type; }); }, edit: () => this.openLinkSheet(n.id, l.to), title: t ? T(t.title, 48) : (all.some(x => x.id === l.to) ? 'Deleted note' : 'Missing note'), reason: l.reason, live: !gone, gone, idColor: gone ? 'var(--faint)' : 'var(--ink-3)', titleDeco: gone ? 'line-through' : 'none', border: gone ? 'rgba(var(--ink-rgb),.12)' : l.reason.trim() ? 'var(--rule)' : 'rgba(var(--accent-rgb),.45)', go: e => t && this.follow(l.to, e), beside: () => t && this.openBeside(l.to), setReason: e => { const v = e.target.value; this.updNote(n.id, x => { x.links[i].reason = v; }); }, remove: () => this.updNote(n.id, x => { x.links.splice(i, 1); }) }; }),
      linkOpts: notes.filter(x => x.id !== n.id && !n.links.some(l => l.to === x.id)).map(x => ({ id: x.id, label: `${x.id} · ${T(x.title, 40)}` })),
      addLink: e => { const v = e.target.value; if (v && v !== n.id) this.openLinkSheet(n.id, v); },
      dragOver: s.dragOver, onDragOver: e => { if (!hasNote(e)) return; e.preventDefault(); e.dataTransfer.dropEffect = 'link'; if (!this.state.dragOver) this.setState({ dragOver: true }); }, onDragLeave: e => { if (!e.currentTarget.contains(e.relatedTarget)) this.setState({ dragOver: false }); }, onDrop: e => { if (!hasNote(e)) return; e.preventDefault(); this.openLinkSheet(n.id, e.dataTransfer.getData(NOTE_MIME)); this.setState({ dragOver: false }); },
      backs, backCount: backs.length, noBacks: !backs.length,
      ...this.vSide(s, n, notes, byId),
      ...(L.stackNote ? { beside: null, layout: [] } : this.vBeside(s, n, notes, byId)),
      entries: d.index.filter(e => e.ids.includes(n.id)).map(e => ({ term: e.term, go: () => this.nav({ view: 'index' }) })),
      entryOpts: d.index.filter(e => !e.ids.includes(n.id)).map(e => ({ term: e.term })), noIndex: !d.index.length, goIndex: () => this.nav({ view: 'index' }),
      addEntry: e => { const v = e.target.value; if (v) this.upd(dd => { const en = dd.index.find(x => x.term === v); if (en && !en.ids.includes(n.id)) en.ids.push(n.id); }); },
      used: d.projects.filter(p => p.items.some(i => i.t === 'n' && i.id === n.id)).map(p => ({ kind: p.kind, title: p.title, go: () => this.nav({ view: 'projects', proj: p.id }) })),
      projOpts: d.projects.filter(p => !p.items.some(i => i.t === 'n' && i.id === n.id)).map(p => ({ id: p.id, title: `${p.kind}: ${T(p.title, 34)}` })),
      addProj: e => { const v = e.target.value; if (v) this.upd(dd => { const p = dd.projects.find(x => x.id === v); if (p) p.items.push({ t: 'n', id: n.id }); }); },
      split: () => this.openSplit(n), del: () => this.askDelete(n, kids.length, backs.length), inGraph: () => this.nav({ view: 'graph', graph: { mode: 'local', depth: s.graph.depth, sel: null } })
    } };
  }
  // A Process draft for a slip, with what Sort already chose for it (D5).
  procFor(fid, source) { const dr = this.state.drafts[fid]; const p = blankProc(fid, source); if (dr) { if (dr.parent != null) { p.parent = dr.parent; p.q = dr.parent; } p.links = (dr.links || []).map(to => ({ to, reason: '' })); } return p; }
  dropDraft(fid) { const dr = Object.assign({}, this.state.drafts); delete dr[fid]; return dr; }
  // Sort (D5): file slips under a note, or link them to it. Like the iPhone, a slip never becomes a note
  // without its own words: each opens in Process with that step done.
  sortSlips(fids, choice, noteId) {
    const s = this.state, live = fids.filter(fid => s.d.fleeting.some(f => f.id === fid)); if (!live.length) return;
    const drafts = Object.assign({}, s.drafts);
    live.forEach(fid => { const dr = Object.assign({ links: [] }, drafts[fid]); if (choice === 'file') dr.parent = noteId; else if (!dr.links.includes(noteId)) dr.links = dr.links.concat([noteId]); drafts[fid] = dr; });
    this.setState({ drafts, slipSel: [], sortOver: null, notePick: null }, () => {
      this.setState({ inboxMode: 'process', proc: this.procFor(live[0]) });
      const what = choice === 'file' ? `under ${noteId || 'a new line of thought'}` : `linked to ${noteId}`;
      this.toast(live.length > 1 ? `${live.length} slips go ${what}. Write each in your own words.` : `It goes ${what}. Now say it in your own words.`);
    });
  }
  async slipMenu(e, fid) {
    const b = bridge(); if (!b || !b.popupMenu) return; e.preventDefault();
    const sel = this.state.slipSel.includes(fid) ? this.state.slipSel : [fid], n = sel.length;
    const pick = await b.popupMenu([{ id: 'process', label: 'Process' }, { separator: true }, { id: 'file', label: n > 1 ? `File ${n} Slips Under…` : 'File Under…' }, { id: 'link', label: n > 1 ? `Link ${n} Slips To…` : 'Link To…' }]);
    if (pick === 'process') this.setState({ inboxMode: 'process', proc: this.procFor(fid) });
    else if (pick === 'file' || pick === 'link') this.setState({ notePick: { fids: sel, choice: pick, q: '', sel: 0 } });
  }
  // --- Import highlights (D7) ---------------------------------------------------------------
  openImport() {
    if (this.state.imp) return;
    this.setState({ imp: { books: [], sel: null, show: 'new', off: {}, busy: '', err: '', drop: false, rw: { has: false, form: false, token: '' } } });
    const b = bridge(); if (b && b.readwise) b.readwise.has().then(has => this.setImp(im => ({ rw: Object.assign({}, im.rw, { has }) })));
  }
  setImp(fn) { this.setState(st => st.imp ? { imp: Object.assign({}, st.imp, typeof fn === 'function' ? fn(st.imp) : fn) } : null); }
  addBooks(books, err) {
    this.setImp(im => { const all = mergeBooks(im.books.concat(books)); const firstNew = books[0] && all.find(x => x.origin === books[0].origin && x.title.toLowerCase() === books[0].title.toLowerCase()); return { books: all, sel: firstNew ? firstNew.origin + '|' + firstNew.title.toLowerCase() : im.sel, busy: '', err: err || (books.length ? '' : 'No highlights found in that file.') }; });
  }
  // Files from the open panel, a drop, or the Dock: My Clippings.txt, the Kindle notebook (HTML), a PDF.
  async importFiles(files) {
    const books = []; let err = '';
    for (const f of files) {
      const name = f.name || 'file', lower = name.toLowerCase();
      try {
        this.setImp({ busy: `Reading ${name}…` });
        if (lower.endsWith('.pdf')) { const { readPdfHighlights } = await import('./pdfRead.js'); const bytes = f.bytes ? new Uint8Array(f.bytes) : new Uint8Array(await f.file.arrayBuffer()); books.push(...await readPdfHighlights(bytes, name)); }
        else { const text = f.text != null ? f.text : await f.file.text(); books.push(...(/<html|class=["']noteText/i.test(text) ? parseKindleNotebook(text) : parseMyClippings(text))); }
      } catch (e) { err = `Couldn't read ${name}.`; }
    }
    this.addBooks(books, err);
  }
  async readwiseSync() {
    const b = bridge(); if (!b || !b.readwise) return;
    this.setImp({ busy: 'Fetching from Readwise…', err: '' });
    const r = await b.readwise.fetch();
    if (!r.ok) return this.setImp({ busy: '', err: r.error });
    this.addBooks(r.pages.flatMap(p => parseReadwiseExport(p).books));
  }
  vImport(s, d) {
    const im = s.imp; if (!im) return { open: false };
    const T = SB.trunc, known = knownQuotes(d), b = bridge();
    const key = bk => bk.origin + '|' + bk.title.toLowerCase();
    const isNew = h => !hasHighlight(d, h, known);
    const books = im.books.map(bk => { const fresh = bk.highlights.filter(isNew).length; return { key: key(bk), bk, title: T(bk.title, 44), meta: `${bk.origin} · ${bk.highlights.length}`, fresh, freshText: fresh ? `${fresh} new` : 'all in', on: key(bk) === im.sel, pick: () => this.setImp({ sel: key(bk) }), tint: bk.origin === 'PDF' ? 'rgba(var(--accent-rgb),.22)' : bk.origin === 'Readwise' ? 'rgba(var(--blue-rgb),.22)' : 'rgba(var(--gold-rgb),.3)' }; });
    const cur = books.find(x => x.on) || books[0];
    const offKey = (bk, h) => key(bk) + '#' + normalizedQuote(h.text);
    let rows = [], picked = [];
    if (cur) {
      const all = cur.bk.highlights.map(h => ({ h, fresh: isNew(h) }));
      picked = all.filter(x => x.fresh && !im.off[offKey(cur.bk, x.h)]).map(x => x.h);
      rows = all.filter(x => im.show === 'all' || x.fresh).map(x => { const k = offKey(cur.bk, x.h), on = x.fresh && !im.off[k]; return { key: k, text: quoteLine({ text: x.h.text, page: '' }), page: x.h.page ? `p. ${x.h.page}` : '', note: x.h.note, hasNote: !!x.h.note, fresh: x.fresh, on, label: x.fresh ? `${on ? 'Send' : "Don't send"}: ${T(x.h.text, 80)}` : `Already in your box: ${T(x.h.text, 80)}`, toggle: () => { if (x.fresh) this.setImp(i => ({ off: Object.assign({}, i.off, { [k]: !i.off[k] }) })); } }; });
    }
    const send = () => {
      if (!cur || !picked.length) return;
      let n = 0; this.upd(dd => { n = importHighlights(dd, cur.bk, picked, Date.now()); });
      const rest = books.filter(x => x.key !== cur.key && x.fresh);
      this.setImp({ sel: rest[0] ? rest[0].key : cur.key });
      this.toast(`${picked.length} highlight${picked.length > 1 ? 's' : ''} from ${T(cur.bk.title, 30)} went to the inbox, and into its literature note.`, rest.length ? '' : 'Open inbox', rest.length ? null : () => { this.setState({ imp: null }); this.nav({ view: 'inbox' }); });
    };
    return { open: true, books, hasBooks: books.length > 0, cur: cur ? { title: T(cur.bk.title, 60), fresh: cur.fresh, origin: cur.bk.origin } : null, rows, allIn: !!cur && !cur.fresh,
      show: [['new', 'New'], ['all', 'All']].map(([k, l]) => ({ key: k, label: l, on: im.show === k, pick: () => this.setImp({ show: k }) })),
      count: picked.length, sendLabel: picked.length ? `Send ${picked.length} to inbox` : 'Send to inbox', canSend: picked.length > 0, send,
      busy: im.busy, err: im.err, drop: im.drop, close: () => this.setState({ imp: null }), stop: e => e.stopPropagation(),
      fileRef: this.impFileRef || (this.impFileRef = React.createRef()), chooseFile: () => this.impFileRef.current && this.impFileRef.current.click(),
      onFile: e => { const fs = Array.from(e.target.files || []); e.target.value = ''; this.importFiles(fs.map(f => ({ name: f.name, file: f }))); },
      onDragOver: e => { if (!Array.from(e.dataTransfer.types).includes('Files')) return; e.preventDefault(); if (!im.drop) this.setImp({ drop: true }); },
      onDragLeave: e => { if (!e.currentTarget.contains(e.relatedTarget)) this.setImp({ drop: false }); },
      onDrop: e => { e.preventDefault(); const fs = Array.from(e.dataTransfer.files || []); this.setImp({ drop: false }); this.importFiles(fs.map(f => ({ name: f.name, file: f }))); },
      rw: { can: !!(b && b.readwise), has: im.rw.has, form: im.rw.form, token: im.rw.token,
        open: () => { if (im.rw.has) this.readwiseSync(); else this.setImp(i => ({ rw: Object.assign({}, i.rw, { form: true }) })); },
        onToken: e => { const v = e.target.value; this.setImp(i => ({ rw: Object.assign({}, i.rw, { token: v }) })); },
        save: async () => { this.setImp({ busy: 'Checking the token…', err: '' }); const r = await b.readwise.save(im.rw.token); if (!r.ok) return this.setImp({ busy: '', err: r.error }); this.setImp(i => ({ busy: '', rw: { has: true, form: false, token: '' } })); this.readwiseSync(); },
        cancel: () => this.setImp(i => ({ rw: Object.assign({}, i.rw, { form: false, token: '' }) })),
        forget: async () => { await b.readwise.forget(); this.setImp(i => ({ rw: { has: false, form: false, token: '' } })); this.toast('Readwise disconnected. The token was removed from this computer.'); } } };
  }
  vInbox(s, d, notes, byId, mobile) {
    const T = SB.trunc, pr = s.proc, slip = pr && d.fleeting.find(f => f.id === pr.fid);
    const sortMode = s.inboxMode === 'sort', picked = id => s.slipSel.includes(id);
    const fleet = d.fleeting.map((f, fi) => { const delay = Math.min(fi, 8) * 35 + 'ms'; const days = Math.floor((Date.now() - f.ts) / SB.DAY), sel = !!slip && slip.id === f.id, stale = days >= 4; return { key: f.id, delay, text: f.text, origin: f.origin, agoText: (days < 1 ? 'today' : days === 1 ? 'yesterday' : `${days} days`) + (stale ? ' · going stale' : ''), agoColor: stale ? 'var(--accent-on-slip)' : 'var(--ink-4)', bg: sel ? 'var(--hl)' : 'rgba(var(--slip-rgb),.85)', ring: sortMode ? (picked(f.id) ? '0 0 0 2px var(--accent), 0 8px 20px rgba(var(--shadow-rgb-3),.12)' : '0 1px 2px rgba(var(--shadow-rgb-3),.06)') : sel ? '0 0 0 2px var(--ink), 0 8px 20px rgba(var(--shadow-rgb-3),.12)' : '0 1px 2px rgba(var(--shadow-rgb-3),.06)', pick: () => this.setState({ proc: this.procFor(f.id) }),
      selected: picked(f.id), glyph: originGlyph(f.origin), draftText: draftText(s.drafts[f.id]), hasDraft: !!s.drafts[f.id], draggable: sortMode,
      click: e => { if (sortMode) { if (e.metaKey || e.ctrlKey || e.shiftKey) this.setState({ slipSel: picked(f.id) ? s.slipSel.filter(x => x !== f.id) : s.slipSel.concat([f.id]) }); else this.setState({ slipSel: picked(f.id) && s.slipSel.length === 1 ? [] : [f.id] }); } else this.setState({ proc: this.procFor(f.id) }); },
      keyDown: e => { if (e.key === 'Enter') { e.preventDefault(); this.setState({ inboxMode: 'process', proc: this.procFor(f.id) }); } else if (e.key === ' ' && sortMode) { e.preventDefault(); this.setState({ slipSel: picked(f.id) ? s.slipSel.filter(x => x !== f.id) : s.slipSel.concat([f.id]) }); } },
      drag: e => { const ids = picked(f.id) ? s.slipSel : [f.id]; e.dataTransfer.setData(SLIP_MIME, JSON.stringify(ids)); e.dataTransfer.setData('text/plain', ids.map(id => (d.fleeting.find(x => x.id === id) || {}).text).join('\n')); e.dataTransfer.effectAllowed = 'copyLink'; if (!picked(f.id)) this.setState({ slipSel: [f.id] }); },
      menu: e => this.slipMenu(e, f.id) }; });
    const stacked = s.w < 1180;
    let P = { none: !slip, active: !!slip, showList: !(stacked && slip), listDisplay: stacked && slip ? 'none' : 'flex', mobileBack: stacked && !!slip, back: () => this.setState({ proc: null }) };
    if (slip) {
      const setP = patch => this.setState(st => ({ proc: Object.assign({}, st.proc, typeof patch === 'function' ? patch(st.proc) : patch) }));
      const q = (pr.q || '').toLowerCase().trim();
      const pool = notes.filter(x => !q || x.id.startsWith(q) || (x.title || '').toLowerCase().includes(q));
      const cands = pool.slice(0, q ? 9 : 8).map(x => { const sel = pr.parent === x.id; return { id: x.id, title: T(x.title, 56), becomes: SB.nextChild(x.id, d.notes), border: sel ? '2px solid var(--ink)' : '1px solid var(--rule)', bg: sel ? 'var(--surface)' : 'rgba(var(--glass),.5)', becColor: sel ? 'var(--accent)' : 'var(--muted)', pick: () => setP({ parent: x.id }) }; });
      const topSel = pr.parent === '';
      cands.push({ id: '—', title: notes.length ? 'Start a new line of thought' : 'Your first note', becomes: SB.nextChild('', d.notes), border: topSel ? '2px solid var(--ink)' : '1px dashed var(--rule-2)', bg: topSel ? 'var(--surface)' : 'transparent', becColor: topSel ? 'var(--accent)' : 'var(--muted)', pick: () => setP({ parent: '' }) });
      const newId = pr.parent == null ? '…' : SB.nextChild(pr.parent, d.notes);
      const ok1 = pr.title.trim() && pr.body.trim().length > 20, ok2 = pr.parent != null, needLinks = notes.length > 0, ok3 = !needLinks || pr.links.length > 0;
      const st = slip.text.toLowerCase().replace(/^from l-\d+:\s*/, '').trim();
      const copied = st.length > 12 && (pr.body.toLowerCase().includes(st) || pr.title.toLowerCase().trim() === st);
      const hint = copied ? 'Rephrase before filing.' : !pr.title.trim() ? 'Start with a one-line claim.' : !ok1 ? 'Explain it in a few sentences.' : !ok2 ? 'Choose where it goes in the sequence.' : !ok3 ? 'Link it to at least one note.' : pr.links.some(l => !l.reason.trim()) ? 'Ready, though a link without a reason is easy to forget.' : 'Ready to file.';
      const dot = on => on ? ['var(--ink)', 'var(--paper)'] : ['transparent', 'var(--ink)'];
      const can = !!(ok1 && ok2 && ok3 && !copied);
      const pos = d.fleeting.indexOf(slip);
      P = Object.assign(P, {
        slipSrc: (() => { const x = d.sources.find(y => y.id === (pr.source || slip.source)); return x ? { author: x.author, title: x.title, year: x.year } : null; })(), pos: pos + 1, total: d.fleeting.length, slip: slip.text, title: pr.title, body: pr.body, q: pr.q, copied,
        onTitle: e => setP({ title: e.target.value }), onBody: e => setP({ body: e.target.value }), onQ: e => setP({ q: e.target.value }),
        s1bg: dot(ok1)[0], s1fg: dot(ok1)[1], s2bg: dot(ok2)[0], s2fg: dot(ok2)[1], s3bg: dot(ok3 && needLinks)[0], s3fg: dot(ok3 && needLinks)[1],
        cands, needLinks, firstNote: !needLinks,
        links: pr.links.map((l, i) => ({ id: l.to, title: byId[l.to] ? T(byId[l.to].title, 50) : '', reason: l.reason, border: l.reason.trim() ? 'var(--rule)' : 'rgba(var(--accent-rgb),.45)', setReason: e => { const v = e.target.value; setP(p => ({ links: p.links.map((x, j) => j === i ? { ...x, reason: v } : x) })); }, remove: () => setP(p => ({ links: p.links.filter((_, j) => j !== i) })) })),
        linkOpts: notes.filter(x => !pr.links.some(l => l.to === x.id)).map(x => ({ id: x.id, label: `${x.id} · ${T(x.title, 44)}` })),
        addLink: e => { const v = e.target.value; if (v) setP(p => ({ links: p.links.concat([{ to: v, reason: '' }]) })); },
        newId, hint, hintColor: can ? 'var(--ink-1)' : 'var(--muted)', disabled: !can, btnOpacity: can ? 1 : .35,
        discard: () => { const fid = slip.id, copy = Object.assign({}, slip); this.upd(dd => { dd.fleeting = dd.fleeting.filter(f => f.id !== fid); }); const nextS = d.fleeting[pos + 1] || d.fleeting[pos - 1]; this.setState({ proc: nextS && !mobile ? this.procFor(nextS.id) : null, drafts: this.dropDraft(fid) }); this.toast('Slip discarded.', 'Undo', () => this.upd(dd => { dd.fleeting.splice(Math.min(pos, dd.fleeting.length), 0, copy); })); },
        file: () => {
          if (!can) return; const id = newId, fid = slip.id;
          this.upd(dd => { const now = Date.now(); dd.notes.push(SB.mk({ id, title: pr.title.trim(), body: pr.body.trim(), source: pr.source || '', links: pr.links, ownWords: true, oneIdea: false, created: now, edited: now, visited: now })); dd.fleeting = dd.fleeting.filter(f => f.id !== fid); });
          const drafts = this.dropDraft(fid);
          const rest = d.fleeting.filter(f => f.id !== fid), sorted = rest.filter(f => drafts[f.id]), next = sorted[0] || rest[0];
          this.setState({ proc: null, view: 'note', cur: id, editing: false, drafts });
          this.toast(sorted.length ? `Filed as ${id}. ${sorted.length} sorted slip${sorted.length > 1 ? 's' : ''} to go.` : `Filed as ${id}.`, rest.length ? `Next slip (${rest.length})` : '', rest.length ? () => this.nav({ view: 'inbox', inboxMode: 'process', proc: this.procFor(next.id) }) : null);
        }
      });
    }
    const modes = [['sort', 'Sort'], ['process', 'Process']].map(([k, l]) => ({ key: k, label: l, on: s.inboxMode === k, pick: () => this.setState({ inboxMode: k, slipSel: [] }) }));
    let SORT = null;
    if (sortMode) {
      const over = s.sortOver;
      const row = (id, title, pad) => {
        const target = over && over.id === id, link = target && over.link;
        return { id, title, pad, target, label: !target ? '' : link ? `Link to ${id}` : `File as ${SB.nextChild(id, d.notes)}`,
          over: e => { if (!Array.from(e.dataTransfer.types).includes(SLIP_MIME)) return; e.preventDefault(); e.dataTransfer.dropEffect = e.altKey && id ? 'link' : 'copy'; const l = !!(e.altKey && id); if (!over || over.id !== id || over.link !== l) this.setState({ sortOver: { id, link: l } }); },
          leave: e => { if (!e.currentTarget.contains(e.relatedTarget) && this.state.sortOver && this.state.sortOver.id === id) this.setState({ sortOver: null }); },
          drop: e => { if (!Array.from(e.dataTransfer.types).includes(SLIP_MIME)) return; e.preventDefault(); let ids = []; try { ids = JSON.parse(e.dataTransfer.getData(SLIP_MIME)); } catch (err) { /* not ours */ } this.sortSlips(ids, e.altKey && id ? 'link' : 'file', id); } };
      };
      SORT = { rows: notes.map(n => row(n.id, (n.title || '').trim() || 'Untitled', (SB.segs(n.id).length - 1) * 22)), top: row('', 'Start a new line of thought', 0), selCount: s.slipSel.length };
    }
    return { fleet, inboxEmpty: !d.fleeting.length, P, modes, sortMode, SORT, inboxCount: d.fleeting.length };
  }
  vReview(s, d, notes, byId, rv) {
    const T = SB.trunc, touched = s.revTouched;
    const reasonList = [];
    notes.forEach(n => n.links.forEach((l, i) => { const k = n.id + '>' + l.to; if (byId[l.to] && (!l.reason.trim() || touched[k])) reasonList.push({ n, l, i, k }); }));
    const reasons = reasonList.slice(0, 6).map(({ n, l, k }) => ({ key: k, from: n.id, to: l.to, fromTitle: T(n.title, 64), toTitle: T(byId[l.to].title, 64), val: l.reason, done: !!l.reason.trim(), mark: l.reason.trim() ? '✓' : '', go: () => this.go(n.id), onChange: e => { const v = e.target.value; this.setState(st => ({ revTouched: Object.assign({}, st.revTouched, { [k]: true }) })); this.updNote(n.id, x => { const li = x.links.findIndex(y => y.to === l.to); if (li >= 0) x.links[li].reason = v; }); } }));
    const lim = (arr, k) => arr.slice(0, k);
    const islands = lim(rv.islands, 5).map(n => ({ id: n.id, title: T(n.title, 70), go: () => this.go(n.id), opts: notes.filter(x => x.id !== n.id).map(x => ({ id: x.id, label: `${x.id} · ${T(x.title, 40)}` })), add: e => { const v = e.target.value; if (v) { this.updNote(n.id, x => { x.links.push({ to: v, reason: '' }); }); this.toast(`Linked ${n.id} → ${v}. Say why in the list above.`); } } }));
    const unreachable = lim(rv.unreachable, 5).map(n => ({ id: n.id, title: T(n.title, 70), go: () => this.go(n.id), opts: d.index.map(e => ({ term: e.term })), add: e => { const v = e.target.value; if (v) this.upd(dd => { const en = dd.index.find(x => x.term === v); if (en && !en.ids.includes(n.id)) en.ids.push(n.id); }); } }));
    const unchecked = lim(rv.unchecked, 5).map(n => ({ id: n.id, title: T(n.title, 70), go: () => this.go(n.id), needOwn: !n.ownWords, needOne: !n.oneIdea, markOwn: () => this.updNote(n.id, x => { x.ownWords = true; }), markOne: () => this.updNote(n.id, x => { x.oneIdea = true; }), split: () => { this.go(n.id); setTimeout(() => this.openSplit(this.state.d.notes.find(x => x.id === n.id)), 0); } }));
    const more = (arr, k) => arr.length > k ? `+ ${arr.length - k} more` : '';
    const contradictions = lim(rv.contradictions, 5).map(c => ({ key: c.from + '|' + c.to, from: c.from, to: c.to, fromTitle: T(byId[c.from].title, 56), toTitle: T(byId[c.to].title, 56), reason: c.reason, go: () => this.go(c.from) }));
    const resurface = rv.resurface.map(n => ({ id: n.id, title: T(n.title, 70), when: 'Last opened ' + SB.ago(n.visited || n.edited), go: () => this.go(n.id) }));
    return { R: {
      total: rv.total, noNotes: !notes.length, hasNotes: notes.length > 0, clean: notes.length > 0 && rv.total === 0, summary: rv.total ? `${rv.total} thing${rv.total > 1 ? 's' : ''} to tend to` : 'Nothing to tend to',
      reasons, hasReasons: reasons.length > 0, reasonCount: rv.noReason.length, reasonsMore: more(reasonList, 6),
      islands, hasIslands: islands.length > 0, islandCount: rv.islands.length, islandsMore: more(rv.islands, 5),
      unreachable, hasUnreachable: unreachable.length > 0, unreachCount: rv.unreachable.length, unreachMore: more(rv.unreachable, 5), noIndex: !d.index.length, goIndex: () => this.nav({ view: 'index' }),
      unchecked, hasUnchecked: unchecked.length > 0, uncheckedCount: rv.unchecked.length, uncheckedMore: more(rv.unchecked, 5),
      contradictions, hasContradictions: contradictions.length > 0, contradictionCount: rv.contradictions.length, contradictionsMore: more(rv.contradictions, 5),
      resurface, hasResurface: resurface.length > 0, random: () => this.random(), goInbox: () => this.nav({ view: 'inbox' })
    } };
  }
  vGraph(s, notes, byId, curId, mobile) {
    const T = SB.trunc, g = s.graph;
    if (!notes.length) return { G: { has: false, none: true } };
    const center = curId, gr = SB.buildGraph(notes, g.mode, center, g.depth);
    const sel = byId[g.sel] && gr.pos[g.sel] ? g.sel : center;
    const touches = e => e.a === sel || e.b === sel;
    // D8 filters: what doesn't match is dimmed, never removed, so the shape of the box stays readable.
    // "Around" a note follows the note you're on, so the filter stays meaningful as you move.
    const f = s.graphFilter, on = filterActive(f), kept = applyGraphFilter(f.around.kind === 'note' ? Object.assign({}, f, { around: Object.assign({}, f.around, { id: center }) }) : f, gr, notes, s.d.projects);
    const setF = patch => this.setState(st => ({ graphFilter: Object.assign({}, st.graphFilter, patch) }));
    const nodes = Object.entries(gr.pos).map(([id, p]) => {
      const dim = !kept.nodes.has(id);
      const isC = g.mode === 'local' && id === center, isS = id === sel, isl = gr.island(id), root = g.mode === 'whole' && p.ring === 0;
      const size = isC ? 18 : root ? 14 : 10;
      // Canvas titles only where there's room: local 1-step (centre + ring), or an explicitly picked node. Everything else: ID + hover title + side panel.
      const roomy = g.mode === 'local' && g.depth === 1 && !mobile;
      const picked = !!g.sel && isS;
      const showLabel = (roomy && (isC || p.ring === 1)) || picked;
      const full = isS || isC;
      const above = p.y < 50 && !isC, off = size / 2 + 8;
      const side = p.x > 82 ? 'right' : p.x < 18 ? 'left' : 'mid';
      const hx = side === 'right' ? 'calc(-100% + 14px)' : side === 'left' ? '-14px' : '-50%';
      const labelTf = above ? `translate(${hx}, calc(-100% - ${off}px))` : `translate(${hx}, ${off + 16}px)`;
      return { id, left: p.x + '%', top: p.y + '%', size: size + 'px', tf: `translate(-50%, -${size / 2}px)`, labelTf, labelZ: isS ? 2 : 1, labelBg: isS ? 'rgba(var(--paper-rgb),.96)' : 'rgba(var(--paper-rgb),.82)', labelMax: full ? '170px' : '120px', bg: isS && !isC ? 'var(--accent)' : isC ? 'var(--ink)' : isl ? 'rgba(var(--paper-rgb),.6)' : 'var(--card)', border: isS ? 'var(--accent)' : isl ? 'var(--faint)' : 'var(--ink)', bstyle: isl ? 'dashed' : 'solid', label: showLabel ? T(byId[id].title, full ? (mobile ? 30 : 48) : 26) : '', labelAlign: side === 'right' ? 'right' : side === 'left' ? 'left' : 'center', fullTitle: `${id} · ${byId[id].title}`, hasLabel: showLabel, idColor: isS ? 'var(--accent)' : 'var(--ink)', z: isS || isC ? 3 : 2, op: dim ? .22 : 1, dim, pick: e => { e.stopPropagation(); this.setState({ graph: Object.assign({}, g, { sel: id }) }); }, open: e => { e.stopPropagation(); this.go(id); } };
    });
    const lines = gr.edges.map((e, i) => { const a = gr.pos[e.a], b = gr.pos[e.b], hot = touches(e), lt = LT[e.linkType], dim = !kept.edges.has(i); return React.createElement('line', { key: i, 'data-kind': edgeKind(e), 'data-dim': dim ? '1' : '0', x1: a.x, y1: a.y, x2: b.x, y2: b.y, style: { stroke: hot && !lt ? 'var(--ink)' : e.type === 'seq' ? 'var(--graph-seq)' : lt ? lt.color : 'var(--edge)' }, strokeOpacity: dim ? .08 : hot ? 1 : lt ? .85 : 1, strokeWidth: hot ? 2.2 : 1.3, strokeDasharray: e.type === 'seq' ? 'none' : lt ? (lt.dash || 'none') : e.weak ? '1.5 5' : '5 4', vectorEffect: 'non-scaling-stroke', strokeLinecap: 'round' }); });
    const edgesEl = React.createElement('svg', { viewBox: '0 0 100 100', preserveAspectRatio: 'none', style: { position: 'absolute', inset: 0, width: '100%', height: '100%', overflow: 'visible', pointerEvents: 'none' } }, lines);
    const sn = byId[sel];
    const lc = sn.links.filter(l => byId[l.to]).length, bc = notes.filter(x => x.links.some(l => l.to === sel)).length;
    const islandList = notes.filter(n => !n.links.some(l => byId[l.to]) && !notes.some(x => x.links.some(l => l.to === n.id)));
    const seg = (cur, val, label, fn) => ({ label, bg: cur === val ? 'var(--sel-fill)' : 'transparent', color: cur === val ? 'var(--sel-label)' : 'var(--ink-3)', pick: fn });
    return { G: {
      has: true, none: false, nodes, edgesEl, lonely: g.mode === 'local' && gr.count === 1,
      modes: [seg(g.mode, 'local', 'Around this note', () => this.setState({ graph: Object.assign({}, g, { mode: 'local', sel: null }) })), seg(g.mode, 'whole', 'Whole box', () => this.setState({ graph: Object.assign({}, g, { mode: 'whole', sel: null }) }))],
      showDepth: g.mode === 'local', depths: [seg(g.depth, 1, '1 step', () => this.setState({ graph: Object.assign({}, g, { depth: 1 }) })), seg(g.depth, 2, '2 steps', () => this.setState({ graph: Object.assign({}, g, { depth: 2 }) }))],
      centerId: center, centerTitle: T(byId[center].title, 60), count: gr.count,
      selId: sel, selTitle: (sn.title || '').trim() || 'Untitled', selExcerpt: T(SB.plain(stripMarkers(sn.body)).replace(/\n+/g, ' '), 180), selStats: `${lc} link${lc === 1 ? '' : 's'} out · ${bc} in`, selIsland: !lc && !bc,
      canCenter: g.mode === 'local' && sel !== center, open: () => this.go(sel), recenter: () => this.setState({ cur: sel, graph: Object.assign({}, g, { sel: null }) }), clear: () => this.setState({ graph: Object.assign({}, g, { sel: null }) }),
      filter: {
        active: on, count: `${kept.nodes.size} of ${Object.keys(gr.pos).length} notes`, clear: () => this.setState({ graphFilter: defaultFilter() }),
        show: [['withSource', 'With a source'], ['withoutSource', 'Without a source']].map(([k, label]) => ({ key: k, label, on: f[k], toggle: () => setF({ [k]: !f[k] }) })),
        edges: EDGE_KINDS.map(k => { const lt = LT[k]; return { key: k, label: lt ? lt.label : k === 'seq' ? 'Sequence' : 'No type', on: f.edges.includes(k), color: lt ? lt.color : k === 'seq' ? 'var(--graph-seq)' : 'var(--edge)', line: lt ? lt.line : k === 'seq' ? 'solid' : 'dashed', toggle: () => setF({ edges: f.edges.includes(k) ? f.edges.filter(x => x !== k) : f.edges.concat(k) }) }; }),
        around: [{ key: 'everything', label: 'Everything', a: { kind: 'everything' } }, { key: 'n1', label: `${center} · 1 step`, a: { kind: 'note', steps: 1 } }, { key: 'n2', label: `${center} · 2 steps`, a: { kind: 'note', steps: 2 } }, { key: 'islands', label: 'Islands', a: { kind: 'islands' } }]
          .concat(s.d.projects.slice(0, 4).map(p => ({ key: 'p' + p.id, label: T(p.title || p.kind, 24), a: { kind: 'project', id: p.id } })))
          .map(o => ({ key: o.key, label: o.label, on: JSON.stringify(o.a) === JSON.stringify(f.around), pick: () => setF({ around: o.a }) }))
      },
      islands: islandList.slice(0, 8).map(n => ({ id: n.id, title: T(n.title, 44), pick: () => this.setState({ cur: n.id, graph: Object.assign({}, g, { mode: 'local', sel: null }) }) })), hasIslands: islandList.length > 0, islandCount: islandList.length
    } };
  }
  vLit(s, d) {
    const lt = s.lit, len = lt.text.trim().length;
    const setL = k => e => { const v = e.target.value; this.setState(st => ({ lit: Object.assign({}, st.lit, { [k]: v }) })); };
    const quote = /^\s*["“'‘]/.test(lt.text) || /["“][^"”]{40,}["”]?/.test(lt.text);
    const can = !!lt.src && len > 0 && len <= 600;
    const warn = len > 280 ? 'Too long for a literature note. Keep only what you\'ll need, in your words.' : quote ? 'Looks like a quote. Rephrase it, or keep the quote short and note the page.' : (len > 0 && lt.src && !lt.page.trim()) ? 'Add the page so you can find it again.' : '';
    const litGroups = d.sources.filter(x => d.lit.some(l => l.src === x.id)).map(x => ({
      key: x.id, title: x.title, author: x.author, year: x.year,
      add: () => { this.setState({ lit: Object.assign({}, s.lit, { src: x.id }) }); if (this._litTop) this._litTop.scrollTop = 0; },
      notes: d.lit.filter(l => l.src === x.id).map(l => ({ id: l.id, text: l.text, pageText: l.page ? `p. ${l.page}` : '', develop: () => { const fid = 'f' + Date.now(); this.upd(dd => { dd.fleeting.unshift({ id: fid, text: `From ${l.id}: ${l.text}`, origin: 'Literature note', ts: Date.now() }); }); this.nav({ view: 'inbox', proc: blankProc(fid, l.src) }); } }))
    }));
    const orphans = d.lit.filter(l => !d.sources.some(x => x.id === l.src));
    return { LT: {
      hasSources: d.sources.length > 0, noSources: !d.sources.length, goSources: () => this.nav({ view: 'sources' }), ref: this.litTopRef,
      src: lt.src, text: lt.text, page: lt.page, onSrc: setL('src'), onText: setL('text'), onPage: setL('page'),
      count: `${len} / 280`, countColor: len > 280 ? 'var(--accent)' : 'var(--muted)', warn, hasWarn: !!warn, warnColor: len > 280 || quote ? 'var(--accent)' : 'var(--muted)',
      disabled: !can, opacity: can ? 1 : .35,
      save: () => { if (!can) return; this.upd(dd => { const max = dd.lit.reduce((m, l) => Math.max(m, +String(l.id).replace(/\D/g, '') || 0), 0); dd.lit.push({ id: 'L-' + (max + 1), src: lt.src, text: lt.text.trim(), page: lt.page.trim() }); }); this.setState({ lit: { src: lt.src, text: '', page: '' } }); this.toast('Literature note saved.'); },
      empty: !d.lit.length, hasOrphans: orphans.length > 0, orphanText: `${orphans.length} literature note${orphans.length > 1 ? 's' : ''} belong to a deleted source.`
    }, litGroups };
  }
  vMisc(s, d, notes, byId) {
    const T = SB.trunc;
    // sources
    const srcRows = d.sources.map(x => { const lc = d.lit.filter(l => l.src === x.id).length, cc = notes.filter(m => m.source === x.id).length; const le = s.srcLink && s.srcLink.id === x.id ? s.srcLink : null; const setLink = v => this.setState({ srcLink: v });
      const saveLink = () => { const u = SB.normalizeLink(le.val); if (u === false) return setLink(Object.assign({}, le, { err: 'That doesn\'t look like a web address.' })); this.upd(dd => { const y = dd.sources.find(z => z.id === x.id); if (!y) return; if (u) y.url = u; else delete y.url; }); setLink(null); };
      return { url: x.url || '', linkLabel: x.url ? SB.linkLabel(x.url) : '', stop: e => e.stopPropagation(),
        editLink: e => { e.stopPropagation(); setLink({ id: x.id, val: x.url || '', err: '' }); },
        link: le && { val: le.val, err: le.err, hasErr: !!le.err, onVal: e => setLink(Object.assign({}, le, { val: e.target.value, err: '' })), save: e => { if (e) e.stopPropagation(); saveLink(); }, cancel: e => { if (e) e.stopPropagation(); setLink(null); }, onKey: e => { if (e.key === 'Enter') saveLink(); if (e.key === 'Escape') setLink(null); } },
        key: x.id, title: x.title, author: x.author, year: x.year || '—', kind: x.kind, litCount: lc, citeCount: cc, meta: `${x.author} · ${x.year || 'n.d.'} · ${lc} lit · ${cc} cited`, go: () => this.nav({ view: 'lit', lit: { src: x.id, text: '', page: '' } }), remove: e => { e.stopPropagation(); this.setState({ confirm: { title: `Remove "${T(x.title, 40)}"?`, body: (lc || cc) ? `${lc} literature note${lc === 1 ? '' : 's'} will be deleted with it. ${cc} permanent note${cc === 1 ? '' : 's'} keep their text but lose the citation.` : 'Nothing references this source yet.', ok: 'Remove source', danger: true, run: () => { this.upd(dd => { dd.sources = dd.sources.filter(y => y.id !== x.id); dd.lit = dd.lit.filter(l => l.src !== x.id); dd.notes.forEach(m => { if (m.source === x.id) { m.source = ''; m.page = ''; } }); }); this.setState({ confirm: null }); } } }); } }; });
    const sd = s.srcDraft, setSd = k => e => { const v = e.target.value; this.setState(st => ({ srcDraft: Object.assign({}, st.srcDraft, { [k]: v, err: '' }) })); };
    const srcDraft = { title: sd.title, author: sd.author, year: sd.year, kind: sd.kind, err: sd.err, hasErr: !!sd.err, onTitle: setSd('title'), onAuthor: setSd('author'), onYear: setSd('year'), onKind: setSd('kind'), url: sd.url || '', onUrl: setSd('url'), onUrlKey: e => { if (e.key === 'Enter') srcDraft.save(); },
      save: () => { const t = sd.title.trim(); if (!t) return this.setState({ srcDraft: Object.assign({}, sd, { err: 'A source needs a title.' }) }); if (sd.year.trim() && !/^\d{3,4}$/.test(sd.year.trim())) return this.setState({ srcDraft: Object.assign({}, sd, { err: 'Year should be a number, like 2017.' }) }); if (d.sources.some(x => x.title.toLowerCase() === t.toLowerCase() && x.author.toLowerCase() === (sd.author.trim() || 'Unknown').toLowerCase())) return this.setState({ srcDraft: Object.assign({}, sd, { err: 'That source is already in your list.' }) }); const url = SB.normalizeLink(sd.url); if (url === false) return this.setState({ srcDraft: Object.assign({}, sd, { err: 'That doesn\'t look like a web address.' }) }); this.upd(dd => { const src = { id: 's' + Date.now(), title: t, author: sd.author.trim() || 'Unknown', year: sd.year.trim(), kind: sd.kind }; if (url) src.url = url; dd.sources.push(src); }); this.setState({ srcDraft: { title: '', author: '', year: '', kind: 'Book', url: '', err: '' } }); this.toast('Source added. Take literature notes as you read it.'); } };
    // index
    const idxRows = d.index.map(e => { const live = e.ids.filter(i => byId[i]).sort(SB.cmpId); return { key: e.term, term: e.term, notes: live.map(i => ({ id: i, title: T(byId[i].title, 60), go: () => this.go(i), unpin: ev => { ev.stopPropagation(); this.upd(dd => { const en = dd.index.find(x => x.term === e.term); en.ids = en.ids.filter(x => x !== i); }); } })), empty: !live.length, warnMany: live.length > 4, remove: () => { const run = () => { this.upd(dd => { dd.index = dd.index.filter(x => x.term !== e.term); }); this.setState({ confirm: null }); }; if (live.length) this.setState({ confirm: { title: `Remove "${e.term}"?`, body: `The notes stay; only this entry point goes. ${live.length} note${live.length > 1 ? 's' : ''} may become unreachable from the index.`, ok: 'Remove entry', danger: true, run } }); else run(); } }; });
    const termDraft = s.termDraft, termErr = s.termErr;
    const addTerm = () => { const t = termDraft.trim(); if (!t) return; if (d.index.some(e => e.term.toLowerCase() === t.toLowerCase())) return this.setState({ termErr: `"${t}" is already an entry.` }); this.upd(dd => { dd.index.push({ term: t, ids: [] }); dd.index.sort((a, b) => a.term.localeCompare(b.term)); }); this.setState({ termDraft: '', termErr: '' }); };
    // projects
    const cp = d.projects.find(p => p.id === s.proj) || d.projects[0];
    const projList = d.projects.map(p => { const on = cp && p.id === cp.id; const c = p.items.filter(i => i.t === 'n').length; return { key: p.id, kind: p.kind, title: p.title || 'Untitled project', count: c, bg: on ? 'rgba(var(--glass),.72)' : 'transparent', shadow: on ? '0 1px 2px rgba(var(--shadow-rgb),.06)' : 'none', go: () => this.vt({ proj: p.id }) }; });
    let PR = { has: false, none: true, rows: [], opts: [] };
    if (cp) {
      const edit = fn => this.upd(dd => { const p = dd.projects.find(x => x.id === cp.id); if (p) fn(p); });
      const rows = []; let prevNote = null, bridged = false, gaps = 0;
      cp.items.forEach((it, k) => {
        if (it.t === 'b') { rows.push({ isNote: false, isBridge: true, isGap: false, isGone: false, key: 'b' + k, text: it.text, onText: e => { const v = e.target.value; edit(p => { p.items[k].text = v; }); }, remove: () => edit(p => { p.items.splice(k, 1); }) }); bridged = true; return; }
        const n = byId[it.id];
        if (!n) { rows.push({ isNote: false, isBridge: false, isGap: false, isGone: true, key: 'x' + k, id: it.id, remove: () => edit(p => { p.items.splice(k, 1); }) }); return; }
        if (prevNote && !bridged && !SB.connected(prevNote, it.id, byId)) { gaps++; const at = k; rows.push({ isNote: false, isBridge: false, isGap: true, isGone: false, key: 'g' + k, gapText: `Nothing connects ${prevNote} and ${it.id} yet.`, addBridge: () => edit(p => { p.items.splice(at, 0, { t: 'b', text: '' }); }) }); }
        const ps = SB.plain(stripMarkers(n.body)).split(/\n\s*\n/).filter(x => x.trim());
        rows.push({ isNote: true, isBridge: false, isGap: false, isGone: false, key: 'n' + k, id: n.id, title: (n.title || '').trim() || 'Untitled', paras: ps.map(t => ({ t })), go: () => this.go(n.id), up: () => edit(p => { if (k > 0) { const t = p.items[k - 1]; p.items[k - 1] = p.items[k]; p.items[k] = t; } }), down: () => edit(p => { if (k < p.items.length - 1) { const t = p.items[k + 1]; p.items[k + 1] = p.items[k]; p.items[k] = t; } }), remove: () => edit(p => { p.items.splice(k, 1); }) });
        prevNote = it.id; bridged = false;
      });
      const words = cp.items.reduce((m, it) => m + ((it.t === 'b' ? it.text : (byId[it.id] ? byId[it.id].body : '')) || '').split(/\s+/).filter(Boolean).length, 0);
      const kinds = ['Essay', 'Article', 'Talk', 'Workshop', 'Thesis chapter', 'Book chapter'];
      const fname = `${(cp.title || 'draft').replace(/[^\w\- ]+/g, '').trim().replace(/\s+/g, '-').toLowerCase() || 'draft'}.md`;
      PR = { has: true, none: false, title: cp.title, kind: cp.kind, rows, empty: !cp.items.length, count: cp.items.filter(i => i.t === 'n').length,
        meta: `${cp.items.filter(i => i.t === 'n').length} notes · ~${words} words` + (gaps ? ` · ${gaps} gap${gaps > 1 ? 's' : ''} to bridge` : ''),
        onTitle: e => { const v = e.target.value.replace(/\n/g, ' '); edit(p => { p.title = v; }); }, kinds: kinds.map(k => ({ k })), onKind: e => { const v = e.target.value; edit(p => { p.kind = v; }); },
        opts: notes.filter(x => !cp.items.some(i => i.t === 'n' && i.id === x.id)).map(x => ({ id: x.id, label: `${x.id} · ${T(x.title, 44)}` })),
        add: e => { const v = e.target.value; if (v) edit(p => { p.items.push({ t: 'n', id: v }); }); }, addBridgeEnd: () => edit(p => { p.items.push({ t: 'b', text: '' }); }),
        exportMd: () => this.saveOut(fname, SB.projectMarkdown(cp, d), 'text/markdown', 'Draft saved as Markdown.'),
        copyMd: () => { const md = SB.projectMarkdown(cp, d); if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(md).then(() => this.toast('Draft copied as Markdown.'), () => this.toast('Clipboard blocked. Use Export instead.')); else this.toast('Clipboard unavailable. Use Export instead.'); },
        del: () => this.setState({ confirm: { title: `Delete "${T(cp.title, 40)}"?`, body: 'The notes stay in your slip-box. Only this draft and its bridges are removed.', ok: 'Delete project', danger: true, run: () => { this.upd(dd => { dd.projects = dd.projects.filter(p => p.id !== cp.id); }); this.setState({ confirm: null, proj: null }); } } })
      };
    }
    const addProject = () => { const t = s.projDraft.trim(); if (!t) return; const id = 'p' + Date.now(); this.upd(dd => { dd.projects.push({ id, kind: 'Essay', title: t, items: [] }); }); this.setState({ projDraft: '', proj: id }); };
    // capture home (narrow windows)
    const hr = new Date().getHours(), part = hr < 12 ? 'morning' : hr < 18 ? 'afternoon' : 'evening';
    const lastN = [...notes].sort((a, b) => (b.visited || 0) - (a.visited || 0))[0];
    const first = (s.profile.name || '').trim().split(' ')[0];
    const C = { greeting: first ? `Good ${part}, ${first}` : `Good ${part}`, text: s.capText, onText: e => this.setState({ capText: e.target.value }), save: () => this.saveCap(), canSave: !!s.capText.trim(), canSaveNot: !s.capText.trim(), saveOpacity: s.capText.trim() ? 1 : .35,
      inboxCount: d.fleeting.length, hasInbox: d.fleeting.length > 0, inboxText: d.fleeting.length ? `${d.fleeting.length} slip${d.fleeting.length > 1 ? 's' : ''} waiting` : 'Inbox is clear', process: () => this.nav({ view: 'inbox' }),
      recent: d.fleeting.slice(0, 3).map(f => ({ key: f.id, text: f.text, when: SB.ago(f.ts) })), hasRecent: d.fleeting.length > 0,
      hasLast: !!lastN, lastId: lastN ? lastN.id : '', lastTitle: lastN ? T(lastN.title, 60) : '', openLast: () => lastN && this.go(lastN.id) };
    return { srcRows, srcDraft, srcEmpty: !d.sources.length, idxRows, idxEmpty: !d.index.length, termDraft, termErr, hasTermErr: !!termErr, onTerm: e => this.setState({ termDraft: e.target.value, termErr: '' }), onTermKey: e => { if (e.key === 'Enter') addTerm(); }, addTerm, projList, PR, projDraft: s.projDraft, onProjDraft: e => this.setState({ projDraft: e.target.value }), onProjKey: e => { if (e.key === 'Enter') addProject(); }, addProject, projEmpty: !d.projects.length, C };
  }
  vAccount(s) {
    const c = s.cloud, f = s.acctForm, EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/;
    const needEmail = () => { if (!EMAIL_RE.test(f.email.trim())) throw new Error(f.email.trim() ? 'That doesn\'t look like an email address.' : 'Enter your email first.'); };
    const statusText = { syncing: 'Syncing…', synced: 'Synced', offline: 'Offline · changes will sync when you\'re back', error: 'Couldn\'t sync', off: 'Connecting…' }[c.status] || '';
    return {
      configured: syncConfigured, checked: c.checked, signedIn: !!c.user, signedOut: syncConfigured && c.checked && !c.user,
      email: c.user ? c.user.email : '', via: c.user ? (c.user.provider === 'google' ? 'Signed in with Google' : 'Signed in with email') : '',
      initials: c.user ? (c.user.name || c.user.email || '?').split(/[\s@.]+/).filter(Boolean).map(x => x[0]).join('').slice(0, 2).toUpperCase() : '',
      statusText, statusColor: c.status === 'error' ? 'var(--accent)' : c.status === 'offline' ? 'var(--gold)' : c.status === 'synced' ? 'var(--green)' : 'var(--faint)',
      error: c.error, hasError: !!c.error, info: f.info, hasInfo: !!f.info, busy: f.busy,
      google: googleConfigured, passwordMode: f.mode === 'password', linkMode: f.mode === 'link', sent: f.sent,
      formEmail: f.email, password: f.password, paste: f.paste,
      onEmail: e => this.setAcct({ email: e.target.value }), onPassword: e => this.setAcct({ password: e.target.value }), onPaste: e => this.setAcct({ paste: e.target.value }),
      usePassword: () => this.setAcct({ mode: 'password', info: '' }), useLink: () => this.setAcct({ mode: 'link', info: '' }),
      doGoogle: () => this.acctRun('google', () => this.sync.google()),
      doLink: () => this.acctRun('link', async () => { needEmail(); await this.sync.sendEmailLink(f.email); }, { sent: true }),
      doPaste: () => this.acctRun('paste', () => this.sync.completeEmailLink(f.paste.trim(), f.email), { sent: false, paste: '' }),
      differentEmail: () => { this.sync.cancelEmailLink(); this.setAcct({ sent: false, paste: '', info: '' }); },
      doSignIn: () => this.acctRun('signin', async () => { needEmail(); await this.sync.signIn(f.email, f.password); }, { password: '' }),
      doSignUp: () => this.acctRun('signup', async () => { needEmail(); await this.sync.signUp(f.email, f.password); }, { password: '' }),
      doReset: () => this.acctRun('reset', async () => { needEmail(); await this.sync.resetPassword(f.email); }, { info: 'We sent a link to reset your password. Check your inbox.' }),
      onKey: e => { if (e.key === 'Enter') { if (f.mode === 'password') this.vAccount(this.state).doSignIn(); else this.vAccount(this.state).doLink(); } },
      signOut: () => this.signOutSync(),
      openSettings: () => this.setState({ settings: true, acct: false, navOpen: false, importErr: '' })
    };
  }
  vOverlays(s, d, notes, byId, curId, mobile, rv) {
    const T = SB.trunc;
    const cap = { open: s.cap, text: s.capText, ref: this.capRef, close: () => this.setState({ cap: false }), stop: e => e.stopPropagation(), onText: e => this.setState({ capText: e.target.value }), save: () => this.saveCap(), onKey: e => { if (e.key === 'Enter' && (e.metaKey || e.ctrlKey)) { e.preventDefault(); this.saveCap(); } }, hint: `${IS_MAC ? '⌘' : 'Ctrl+'}↵ save · esc close` };
    // palette
    let pal = { open: false };
    if (s.pal.open) {
      const q = s.pal.q.trim().toLowerCase(), res = [];
      const close = fn => () => { this.setState({ pal: { open: false, q: '', sel: 0 } }); fn(); };
      const cmds = [['New fleeting note', 'N', () => this.openCap()], ['Toggle focus mode', 'F', () => { if (curId) this.nav({ view: 'note', cur: curId, focus: !s.focus }); }], ['Random note', '', () => this.random()], ['Process inbox', '', () => this.nav({ view: 'inbox' })], ['Review the box', '', () => this.nav({ view: 'review' })], ['Open graph', '', () => this.nav({ view: 'graph' })], ['Projects', '', () => this.nav({ view: 'projects' })], ['Settings & data', '', () => this.setState({ settings: true })], [s.dark ? 'Switch to light mode' : 'Switch to dark mode', '', () => this.toggleDark()]];
      const push = (group, kind, label, sub, fn) => res.push({ group, kind, label, sub, run: close(fn) });
      if (!q) {
        [...notes].sort((a, b) => (b.visited || 0) - (a.visited || 0)).slice(0, 5).forEach(n => push('Recent', n.id, T(n.title, 70), '', () => this.go(n.id)));
        cmds.forEach(([l, k, f]) => push('Commands', k || '›', l, '', f));
      } else {
        const scored = notes.map(n => { const t = (n.title || '').toLowerCase(), b = (n.body || '').toLowerCase(); const sc = n.id === q ? 0 : n.id.startsWith(q) ? 1 : t.includes(q) ? 2 : b.includes(q) ? 3 : 9; return { n, sc, bi: b.indexOf(q) }; }).filter(x => x.sc < 9).sort((a, b) => a.sc - b.sc || SB.cmpId(a.n.id, b.n.id)).slice(0, 8);
        scored.forEach(({ n, sc, bi }) => push('Notes', n.id, T(n.title, 70), sc === 3 ? '…' + stripMarkers(SB.plain(n.body).slice(Math.max(0, bi - 30), bi + 60)).replace(/\n+/g, ' ') + '…' : '', () => this.go(n.id)));
        d.sources.filter(x => (x.title + ' ' + x.author).toLowerCase().includes(q)).slice(0, 3).forEach(x => push('Sources', 'SRC', T(x.title, 60), x.author + (x.year ? ' · ' + x.year : ''), () => this.nav({ view: 'lit', lit: { src: x.id, text: '', page: '' } })));
        d.lit.filter(l => l.text.toLowerCase().includes(q)).slice(0, 3).forEach(l => push('Literature', l.id, T(l.text, 70), '', () => this.nav({ view: 'lit' })));
        d.index.filter(e => e.term.toLowerCase().includes(q)).slice(0, 3).forEach(e => push('Index', '#', e.term, `${e.ids.filter(i => byId[i]).length} notes`, () => this.nav({ view: 'index' })));
        cmds.filter(([l]) => l.toLowerCase().includes(q)).forEach(([l, k, f]) => push('Commands', k || '›', l, '', f));
      }
      const sel = Math.max(0, Math.min(s.pal.sel, res.length - 1));
      const looksId = SB.isValidId(q) && !byId[q];
      pal = { open: true, q: s.pal.q, ref: this.palRef, close: () => this.setState({ pal: { open: false, q: '', sel: 0 } }), stop: e => e.stopPropagation(),
        onQ: e => this.setState({ pal: { open: true, q: e.target.value, sel: 0 } }),
        onKey: e => { if (e.key === 'ArrowDown') { e.preventDefault(); this.setState({ pal: Object.assign({}, s.pal, { sel: Math.min(sel + 1, res.length - 1) }) }); } else if (e.key === 'ArrowUp') { e.preventDefault(); this.setState({ pal: Object.assign({}, s.pal, { sel: Math.max(sel - 1, 0) }) }); } else if (e.key === 'Enter') { e.preventDefault(); if (res[sel]) res[sel].run(); } },
        items: res.map((r, i) => Object.assign(r, { showGroup: i === 0 || res[i - 1].group !== r.group, bg: i === sel ? 'rgba(var(--ink-rgb),.06)' : 'transparent', hasSub: !!r.sub, hover: () => { if (s.pal.sel !== i) this.setState({ pal: Object.assign({}, s.pal, { sel: i }) }); } })),
        empty: !res.length, emptyText: looksId ? `No note ${q} yet. IDs are given when you file a note behind its neighbour.` : `Nothing matches "${s.pal.q.trim()}".` };
    }
    // split
    const sp = s.split;
    const SP = sp ? { open: true, id: sp.id, newId: sp.newId, a: sp.a, b: sp.b, title: sp.title, onA: e => this.setState({ split: Object.assign({}, sp, { a: e.target.value }) }), onB: e => this.setState({ split: Object.assign({}, sp, { b: e.target.value }) }), onTitle: e => this.setState({ split: Object.assign({}, sp, { title: e.target.value }) }), ok: () => this.doSplit(), cancel: () => this.setState({ split: null }), stop: e => e.stopPropagation(), disabled: !(sp.b.trim() && sp.title.trim() && sp.a.trim()), opacity: (sp.b.trim() && sp.title.trim() && sp.a.trim()) ? 1 : .35 } : { open: false };
    // confirm
    const cf = s.confirm;
    const CF = cf ? { open: true, title: cf.title, body: cf.body, ok: cf.ok, okBg: cf.danger ? 'var(--accent)' : 'var(--ink)', okColor: cf.danger ? 'var(--on-accent)' : 'var(--paper)', needsText: !!cf.requireText, requireText: cf.requireText || '', typed: cf.typed || '', onTyped: e => this.setState({ confirm: Object.assign({}, cf, { typed: e.target.value }) }), disabled: !!cf.requireText && (cf.typed || '').trim().toLowerCase() !== cf.requireText, opacity: (!cf.requireText || (cf.typed || '').trim().toLowerCase() === cf.requireText) ? 1 : .35, run: () => { if (cf.requireText && (cf.typed || '').trim().toLowerCase() !== cf.requireText) return; cf.run(); }, cancel: () => this.setState({ confirm: null }), stop: e => e.stopPropagation() } : { open: false };
    // link sheet
    const ls = s.linkSheet;
    const LS = ls && byId[ls.from] && byId[ls.to] ? { open: true, from: ls.from, to: ls.to, fromTitle: T(byId[ls.from].title, 60), toTitle: T(byId[ls.to].title, 60), reason: ls.reason, exists: ls.exists, ok: ls.exists ? 'Save' : 'Link', canSave: !!ls.reason.trim(),
      onReason: e => this.setState({ linkSheet: Object.assign({}, ls, { reason: e.target.value }) }),
      onKey: e => { if (e.key === 'Enter' && (e.metaKey || e.ctrlKey)) { e.preventDefault(); this.saveLinkSheet(); } },
      types: [''].concat(LT_ORDER).map(t => ({ key: t || 'none', label: ltLabel(t), on: ls.type === t, color: t ? LT[t].color : 'var(--ink-4)', line: t ? LT[t].line : 'solid', pick: () => this.setState({ linkSheet: Object.assign({}, ls, { type: t }) }) })),
      save: () => this.saveLinkSheet(), cancel: () => this.setState({ linkSheet: null }), stop: e => e.stopPropagation() } : { open: false };
    // note picker: Sort's keyboard twin (File under… / Link to…)
    const np = s.notePick;
    let NP = { open: false };
    if (np) {
      const q = np.q.trim().toLowerCase();
      const list = notes.filter(n => !q || n.id.startsWith(q) || (n.title || '').toLowerCase().includes(q)).slice(0, 40);
      const items = (np.choice === 'file' && !q ? [{ id: '', title: 'Start a new line of thought' }] : []).concat(list.map(n => ({ id: n.id, title: T(n.title, 70) || 'Untitled' })));
      const sel = Math.max(0, Math.min(np.sel, items.length - 1));
      const run = it => it && this.sortSlips(np.fids, np.choice, it.id);
      NP = { open: true, title: np.choice === 'file' ? (np.fids.length > 1 ? `File ${np.fids.length} slips under…` : 'File under…') : (np.fids.length > 1 ? `Link ${np.fids.length} slips to…` : 'Link to…'), q: np.q, activeId: items[sel] ? 'np-' + (items[sel].id || 'top') : undefined,
        onQ: e => this.setState({ notePick: Object.assign({}, np, { q: e.target.value, sel: 0 }) }),
        onKey: e => { if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); this.setState({ notePick: Object.assign({}, np, { sel: Math.max(0, Math.min(items.length - 1, sel + (e.key === 'ArrowDown' ? 1 : -1))) }) }); } else if (e.key === 'Enter') { e.preventDefault(); run(items[sel]); } },
        items: items.map((it, i) => ({ key: it.id || 'top', domId: 'np-' + (it.id || 'top'), id: it.id, title: it.title, on: i === sel, after: np.choice === 'file' ? `becomes ${SB.nextChild(it.id, d.notes)}` : '', pick: () => run(it) })),
        cancel: () => this.setState({ notePick: null }), stop: e => e.stopPropagation() };
    }
    // settings
    const coachDefs = [['strong', 'Strong', 'Checklist and a question on every note'], ['light', 'Light', 'Checklist only'], ['off', 'Off', 'Just the tools']];
    const b = bridge();
    const themeDefs = [['system', 'System'], ['light', 'Light'], ['dark', 'Dark']];
    const ST = s.settings ? {
      acc: this.vAccount(s),
      appearance: themeDefs.map(([v, l]) => ({ key: v, label: l, on: s.theme === v, bg: s.theme === v ? 'var(--ink)' : 'transparent', color: s.theme === v ? 'var(--paper)' : 'var(--ink-3)', pick: () => this.setTheme(v) })), open: true, close: () => this.setState({ settings: false, importErr: '' }), stop: e => e.stopPropagation(), name: s.profile.name,
      where: (s.dataPath ? 'Your notes are saved on this computer, in one file.' : 'Your notes are saved in this browser.') + (s.cloud.user ? ' They also sync to your account.' : ' Nothing leaves this computer.'), dataPath: s.dataPath, canReveal: !!(b && b.reveal), reveal: () => b && b.reveal(),
      onName: e => { const v = e.target.value; this.setState(st => ({ profile: Object.assign({}, st.profile, { name: v }) })); },
      coach: coachDefs.map(([v, l, sub]) => ({ key: v, label: l, sub, bg: s.prefs.coach === v ? 'var(--ink)' : 'rgba(var(--glass),.6)', color: s.prefs.coach === v ? 'var(--paper)' : 'var(--ink)', subColor: s.prefs.coach === v ? 'rgba(var(--paper-rgb-3),.75)' : 'var(--muted)', pick: () => this.setState({ prefs: Object.assign({}, s.prefs, { coach: v }) }) })),
      stats: `${notes.length} note${notes.length === 1 ? '' : 's'} · ${d.fleeting.length} in inbox · ${d.sources.length} source${d.sources.length === 1 ? '' : 's'} · ${d.lit.length} literature note${d.lit.length === 1 ? '' : 's'}`,
      exportJson: () => this.exportJson(), exportMd: () => this.exportMd(), onImport: e => this.importFile(e), importErr: s.importErr, hasImportErr: !!s.importErr,
      sample: () => { if (!d.notes.length && !d.fleeting.length && !d.sources.length) { this.loadSample(); return; } this.setState({ confirm: { title: 'Replace with the sample slip-box?', body: 'This replaces your notes, slips, sources, index and projects with the sample about cognitive diversity and design process. Download a backup first if you want to keep them.', ok: 'Load sample', danger: true, requireText: 'replace', run: () => this.loadSample() } }); },
      wipe: () => this.setState({ confirm: { title: 'Delete every note?', body: (s.cloud.user ? 'This clears notes, slips, sources, literature notes, index and projects on every computer signed in to your account.' : 'This clears notes, slips, sources, literature notes, index and projects.') + ' It can\'t be undone. Download a backup first.', ok: 'Delete everything', danger: true, requireText: 'delete', run: () => { this.setState({ d: SB.EMPTY(), cur: null, proc: null, proj: null, confirm: null, settings: false, view: 'note' }); this.toast('Your slip-box is empty.'); } } })
    } : { open: false };
    const TO = s.toast ? { open: true, msg: s.toast.msg, hasAction: !!s.toast.fn && !!s.toast.label, label: s.toast.label, run: () => { const f = s.toast.fn; this.setState({ toast: null }); if (f) f(); }, close: () => this.setState({ toast: null }), bottom: mobile && !s.focus ? '86px' : '22px' } : { open: false };
    const tabDefs = [['capture', 'Capture', () => this.nav({ view: 'capture' })], ['inbox', 'Inbox', () => this.nav({ view: 'inbox' })], ['note', 'Box', () => this.nav({ view: 'note', cur: curId })], ['search', 'Search', () => this.setState({ pal: { open: true, q: '', sel: 0 } })], ['more', 'More', () => this.setState({ navOpen: true })]];
    const tabs = tabDefs.map(([k, l, fn]) => { const on = s.view === k || (k === 'more' && ['review', 'graph', 'lit', 'sources', 'index', 'projects'].includes(s.view)); const badge = k === 'inbox' ? d.fleeting.length : k === 'more' ? rv.total : 0; return { key: k, label: l, glyph: GLYPH[k], color: on ? 'var(--ink)' : 'var(--muted)', weight: on ? 700 : 500, bg: on ? 'rgba(var(--glass),.7)' : 'transparent', hasBadge: badge > 0, badge, badgeBg: k === 'inbox' ? 'var(--hl)' : 'rgba(var(--accent-rgb),.14)', go: fn }; });
    return { cap, pal, SP, CF, LS, NP, IM: this.vImport(s, d), ST, TO, tabs, exitFocus: () => this.setFocus(false) };
  }
  renderVals() {
    const s = this.state;
    if (!s.ready || !s.d) return { booting: true };
    const w = s.w, mobile = w < 640, narrow = w < 900, stack = w < 1180;
    const d = s.d, all = d.notes;
    const notes = all.filter(n => !n.deleted).sort((a, b) => SB.cmpId(a.id, b.id));
    const byId = {}; notes.forEach(n => { byId[n.id] = n; });
    const curId = byId[s.cur] ? s.cur : (notes[0] && notes[0].id);
    const focus = s.focus && s.view === 'note' && !!curId;
    const rv = SB.buildReview(notes, d.index);
    const T = SB.trunc;
    const rail = !narrow && !focus && !!s.prefs.sideCollapsed;
    const L = {
      mobile, narrow, tablet: narrow && !mobile && !focus, showTabs: mobile && !focus, navOverlay: narrow && s.navOpen, rail, canCollapse: !narrow,
      mainCols: (narrow || focus) ? 'minmax(0,1fr)' : rail ? '60px minmax(0,1fr)' : '252px minmax(0,1fr)',
      pad: mobile ? '8px' : narrow ? '10px' : '14px',
      sideDisplay: focus || rail ? 'none' : (narrow && !s.navOpen ? 'none' : 'flex'), sidePos: narrow ? 'fixed' : 'relative', sideInset: narrow ? '10px' : 'auto', sideW: narrow ? 'min(300px, calc(100vw - 40px))' : 'auto', sideBg: narrow ? 'rgba(var(--side-rgb-2),.95)' : 'rgba(var(--side-rgb),.5)',
      stackNote: stack, noteCols: (stack || focus) ? 'minmax(0,1fr)' : 'minmax(0,1fr) 300px', twoCols: stack ? 'minmax(0,1fr)' : '320px minmax(0,1fr)', graphCols: stack ? 'minmax(0,1fr)' : 'minmax(0,1fr) 300px',
      scrollOuter: stack ? 'auto' : 'hidden', panelOverflow: stack ? 'visible' : 'auto', rows: stack ? 'max-content' : 'minmax(0,1fr)', // wide: one row that fills the window, so panels reach the bottom
      articlePad: focus ? (mobile ? '44px 22px 90px' : '88px 40px 140px') : mobile ? '22px 18px 28px' : narrow ? '28px 28px 32px' : '40px 56px 36px',
      articleMax: focus ? '720px' : '680px', bodySize: focus && !mobile ? '19.5px' : mobile ? '17px' : '18px', titleSize: mobile ? '26px' : focus ? '36px' : '32px',
      pagePad: mobile ? '22px 18px 28px' : narrow ? '28px 28px 32px' : '40px 56px 36px', h1Size: mobile ? '26px' : '30px',
      graphMinH: mobile ? '380px' : stack ? '480px' : '0px', graphFlex: stack ? 'none' : '1',
      srcCols: mobile ? 'minmax(0,1fr) 28px' : 'minmax(0,2.2fr) minmax(0,1.3fr) 52px 44px 48px 28px', srcHead: !mobile, srcMeta: mobile,
      splitCols: mobile ? 'minmax(0,1fr)' : 'minmax(0,1fr) minmax(0,1fr)',
      modalAlign: mobile ? 'flex-end' : 'flex-start', modalPad: mobile ? '0' : '11vh 16px 16px', modalRadius: mobile ? '22px 22px 0 0' : '20px', modalMaxH: mobile ? '88vh' : '78vh',
      headerPad: mobile ? '10px 12px 10px 16px' : '12px 18px 12px 26px', hideOnMobile: mobile ? 'none' : 'inline-flex', mod: MOD,
      titleBar: TITLE_BAR, padTop: TITLE_BAR ? '38px' : (mobile ? '8px' : narrow ? '10px' : '14px'), sideTop: narrow ? (TITLE_BAR ? '40px' : '10px') : 'auto',
      viewKey: s.view + (s.view === 'note' ? ':' + curId + (focus ? ':f' : '') : s.view === 'projects' ? ':' + s.proj : '')
    };
    const views = { capture: 'Capture', note: 'Slip-box', inbox: 'Inbox', review: 'Review', graph: 'Graph', lit: 'Literature notes', sources: 'Sources', index: 'Index', projects: 'Projects' };
    const navDefs = [['inbox', 'Inbox', d.fleeting.length || '', 'y'], ['review', 'Review', rv.total || '', 'r'], ['note', 'Slip-box', notes.length], ['graph', 'Graph', ''], ['lit', 'Literature notes', d.lit.length], ['sources', 'Sources', d.sources.length], ['index', 'Index', d.index.length], ['projects', 'Projects', d.projects.length]];
    const NAV_GLYPH = { inbox: 'tray', review: 'review', note: 'box', graph: 'graph', lit: 'quote', sources: 'book', index: 'hash', projects: 'doc' };
    const nav = navDefs.map(([key, label, count, hl]) => { const on = s.view === key; return { key, label, count, glyph: NAV_GLYPH[key], tip: count ? `${label} (${count})` : label, hasDot: !!(hl && count), dotBg: 'var(--accent)', railBg: on ? 'var(--nav-on)' : 'transparent', railColor: on ? 'var(--accent)' : 'var(--ink-4)', bg: on ? 'var(--nav-on)' : 'transparent', shadow: on ? '0 1px 2px rgba(var(--shadow-rgb),.06)' : 'none', weight: on ? 600 : 400, badgeBg: hl && count ? 'var(--accent)' : 'transparent', badgeColor: hl && count ? 'var(--on-accent)' : 'var(--muted)', go: () => this.nav(key === 'note' ? { view: 'note', cur: curId } : { view: key }) }; });
    const tree = notes.map(n => { const on = s.view === 'note' && curId === n.id; return { id: n.id, title: (n.title || '').trim() || 'Untitled', pad: (8 + (SB.segs(n.id).length - 1) * 11) + 'px', on, bg: on ? 'var(--sel-row)' : 'transparent', idColor: on ? 'var(--accent)' : 'var(--muted)', weight: on ? 600 : 400, go: e => this.follow(n.id, e), drag: e => dragNote(e, n.id), menu: e => this.noteMenu(e, n.id), key: e => { if (e.key === 'Enter') this.go(n.id); } }; });
    const sourceOpts = d.sources.map(x => ({ id: x.id, label: `${x.author} — ${T(x.title, 38)}` }));
    const name = (s.profile.name || '').trim() || 'You';
    const initials = name.split(/\s+/).map(x => x[0]).join('').slice(0, 2).toUpperCase();
    const acc = this.vAccount(s), signedIn = acc.signedIn;
    const syncText = s.sync === 'error' ? 'Couldn\'t save' : signedIn ? acc.statusText : s.sync === 'saving' ? 'Saving…' : 'Saved on this computer';
    const b = bridge();
    const me = { name, initials, syncText, syncColor: s.sync === 'error' ? 'var(--accent)' : signedIn ? acc.statusColor : s.sync === 'saving' ? 'var(--faint)' : 'var(--green)', syncOn: acc.configured, signedIn, email: acc.email, syncLabel: signedIn ? 'Sign out' : 'Sign in to sync…', syncAction: () => { this.setState({ acct: false }); if (signedIn) this.signOutSync(); else acc.openSettings(); }, menu: s.acct, toggle: () => this.setState({ acct: !s.acct }), settings: () => this.setState({ settings: true, acct: false, navOpen: false, importErr: '' }), exportJson: () => this.exportJson(), canReveal: !!(b && b.reveal), reveal: () => { this.setState({ acct: false }); if (b) b.reveal(); }, themeLabel: s.dark ? 'Light mode' : 'Dark mode', toggleTheme: () => this.toggleDark() };
    const banner = s.sync === 'error' ? { show: true, text: this._readOnly ? 'Couldn\'t open your slip-box file, so changes won\'t be saved. Check the file and restart Slipbox.' : 'Couldn\'t save your last change to disk. Download a backup so nothing is lost.', bg: 'rgba(var(--accent-rgb),.08)', border: 'rgba(var(--accent-rgb),.25)', color: 'var(--accent-ink)', hasAction: true, label: 'Download a backup', run: () => this.exportJson() } : { show: false };

    return Object.assign({ booting: false, L, nav, tree, treeEmpty: !notes.length, sourceOpts, me, banner, viewTitle: views[s.view] || 'Slipbox',
      openNav: () => this.setState({ navOpen: true }), closeNav: () => this.setState({ navOpen: false }), toggleSide: () => this.toggleSide(), openPal: () => this.setState({ pal: { open: true, q: '', sel: 0 }, navOpen: false, acct: false }), openCap: () => this.openCap(), randomNote: () => this.random(),
      is: { capture: s.view === 'capture', note: s.view === 'note', inbox: s.view === 'inbox', review: s.view === 'review', graph: s.view === 'graph', lit: s.view === 'lit', sources: s.view === 'sources', index: s.view === 'index', projects: s.view === 'projects' }
    },
    // Only build the view model for the screen that's showing; the others cost a full pass over the box on every keystroke.
    s.view === 'note' && this.vNote(s, d, notes, all, byId, curId, focus, L), s.view === 'inbox' && this.vInbox(s, d, notes, byId, mobile), s.view === 'review' && this.vReview(s, d, notes, byId, rv), s.view === 'graph' && this.vGraph(s, notes, byId, curId, mobile), s.view === 'lit' && this.vLit(s, d), ['sources', 'index', 'projects', 'capture'].includes(s.view) && this.vMisc(s, d, notes, byId), this.vOverlays(s, d, notes, byId, curId, mobile, rv));
  }
  render() { return <Shell v={this.renderVals()} />; }
}
