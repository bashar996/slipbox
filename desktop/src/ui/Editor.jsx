// The note body editor (desktop D1): live Markdown. Styles show as you type; the ** markers show only on the
// line the caret is on, and nested styles combine on one line. Typing [[ opens a popover of notes (↑↓ ↩ esc),
// like Spotlight. ⌘B ⌘I ⌘⇧H and the Format menu apply formatting.
//
// How it works: the text lives in this component as a plain string (the same string the note stores). The
// contenteditable only shows it: every edit is caught in `beforeinput`, applied to the string, and the lines are
// drawn again from format.js. IME composition (dead keys, Arabic, emoji picker) is the one case the browser edits
// the DOM itself; the text is read back when composition ends. Undo and redo are this component's own.
import React from 'react';
import { formatLine, applyFormat, openInlineLink, completeInlineLink, S } from '../format.js';

const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
const IS_MAC = typeof navigator !== 'undefined' && /Mac/.test(navigator.platform || navigator.userAgent);

function lineHtml(line, cur) {
  if (!line) return { cls: 'ln' + (cur ? ' cur' : ''), html: '<br>' };
  const f = formatLine(line);
  let cls = 'ln' + (cur ? ' cur' : '');
  let html = '';
  if (f.prefix) {
    const kind = f.kind === 'heading' ? 'h' : f.kind === 'task' ? (f.done ? 'task done' : 'task') : f.kind === 'bullet' ? 'li' : 'q';
    html += `<span class="pfx pfx-${kind.split(' ')[0]}" data-pfx="1">${esc(line.slice(0, f.prefix))}</span>`;
    cls += ' k-' + kind.replace(' ', ' k-') + (f.kind === 'heading' ? ' h' + f.level : '');
  }
  for (const r of f.runs) {
    const c = [];
    if (r.marker) c.push('mk');
    if (r.style & S.bold) c.push('b');
    if (r.style & S.italic) c.push('i');
    if (r.style & S.strike) c.push('s');
    if (r.style & S.mark) c.push('m');
    if (r.style & S.code) c.push('c');
    if (r.style & S.link) c.push('l');
    html += `<span${c.length ? ` class="${c.join(' ')}"` : ''}${r.link ? ` data-link="${r.link}"` : ''}>${esc(line.slice(r.start, r.end))}</span>`;
  }
  return { cls, html };
}

export class LiveEditor extends React.Component {
  state = { pop: null };   // { start, query, items: [{ id, title } | { create }], sel, top, left }
  text = this.props.value || '';
  undo = []; redo = []; lastKind = ''; lastAt = 0;
  root = null;
  curLine = -1;

  componentDidMount() {
    this.draw();
    // Native beforeinput: React's onBeforeInput is a polyfill without inputType or target ranges.
    this.root.addEventListener('beforeinput', this.onBeforeInput);
    this.onSel = () => this.selectionChanged();
    document.addEventListener('selectionchange', this.onSel);
    if (this.props.api) this.props.api(this);
    if (this.props.autoFocus) this.focusEnd();
  }
  componentWillUnmount() { if (this.props.onFocusChange && this.root && document.activeElement === this.root) this.props.onFocusChange(false); if (this.root) this.root.removeEventListener('beforeinput', this.onBeforeInput); document.removeEventListener('selectionchange', this.onSel); if (this.props.api) this.props.api(null); }
  componentDidUpdate(prev) {
    if (this.props.value !== prev.value && this.props.value !== this.text) { this.text = this.props.value || ''; this.undo = []; this.redo = []; this.draw(); }
  }
  shouldComponentUpdate(np, ns) { return ns !== this.state || np.value !== this.text || np.placeholder !== this.props.placeholder || np.style !== this.props.style; }

  // --- model <-> DOM ----------------------------------------------------------------
  lines() { return this.text.split('\n'); }
  draw(caretLine) {
    const root = this.root; if (!root) return;
    const lines = this.lines();
    const cur = caretLine == null ? this.curLine : caretLine;
    while (root.childNodes.length > lines.length) root.removeChild(root.lastChild);
    while (root.childNodes.length < lines.length) root.appendChild(document.createElement('div'));
    lines.forEach((line, i) => {
      const el = root.childNodes[i];
      if (el.nodeType !== 1) { const d = document.createElement('div'); root.replaceChild(d, el); }
      const div = root.childNodes[i], { cls, html } = lineHtml(line, i === cur);
      if (div._h !== html) { div.innerHTML = html; div._h = html; }
      if (div.className !== cls) div.className = cls;
    });
    root.dataset.empty = this.text ? '' : '1';
  }
  // Global UTF-16 offset of a DOM point.
  offsetOf(node, off) {
    const root = this.root; if (!root || !root.contains(node)) return null;
    if (node === root) { let o = 0; for (let i = 0; i < off && i < root.childNodes.length; i++) o += (root.childNodes[i].textContent || '').length + 1; return Math.min(o, this.text.length); }
    let line = node; while (line.parentNode !== root) line = line.parentNode;
    const li = Array.prototype.indexOf.call(root.childNodes, line);
    let o = 0; for (let i = 0; i < li; i++) o += (root.childNodes[i].textContent || '').length + 1;
    if (node === line) { for (let i = 0; i < off && i < line.childNodes.length; i++) o += (line.childNodes[i].textContent || '').length; return o; }
    const walker = document.createTreeWalker(line, NodeFilter.SHOW_TEXT);
    let t;
    if (node.nodeType === 3) { while ((t = walker.nextNode()) && t !== node) o += t.data.length; return o + off; }
    // An element inside the line: count text before its off-th child.
    const stop = node.childNodes[off] || null;
    while ((t = walker.nextNode())) { if (stop && (stop === t || stop.contains(t))) break; if (!node.contains(t) && (node.compareDocumentPosition(t) & Node.DOCUMENT_POSITION_FOLLOWING)) break; o += t.data.length; }
    return o;
  }
  // DOM point for a global offset. Prefers visible text, and the end of the earlier run at a boundary.
  pointAt(o) {
    const root = this.root, lines = this.lines();
    let li = 0, acc = 0;
    while (li < lines.length - 1 && o > acc + lines[li].length) { acc += lines[li].length + 1; li++; }
    const div = root.childNodes[li]; if (!div) return { node: root, off: 0 };
    let rest = Math.max(0, Math.min(o - acc, lines[li].length));
    if (!lines[li]) return { node: div, off: 0 };
    const walker = document.createTreeWalker(div, NodeFilter.SHOW_TEXT);
    let t, last = null;
    while ((t = walker.nextNode())) {
      const hidden = t.parentNode && t.parentNode.offsetParent === null && t.parentNode !== div;
      if (rest <= t.data.length && !hidden) return { node: t, off: rest };
      if (rest < t.data.length) return { node: t, off: rest };
      rest -= t.data.length; last = t;
    }
    return last ? { node: last, off: last.data.length } : { node: div, off: 0 };
  }
  getSel() {
    const s = window.getSelection(); if (!s || !s.rangeCount || !this.root) return null;
    const r = s.getRangeAt(0);
    const a = this.offsetOf(r.startContainer, r.startOffset), b = this.offsetOf(r.endContainer, r.endOffset);
    if (a == null || b == null) return null;
    return { lo: Math.min(a, b), hi: Math.max(a, b) };
  }
  setSel(lo, hi) {
    if (!this.root) return;
    const a = this.pointAt(lo), b = hi === lo ? a : this.pointAt(hi);
    const s = window.getSelection(); const r = document.createRange();
    try { r.setStart(a.node, a.off); r.setEnd(b.node, b.off); s.removeAllRanges(); s.addRange(r); } catch (e) {}
  }
  lineOf(o) { let n = 0; for (let i = 0; i < o && i < this.text.length; i++) if (this.text.charCodeAt(i) === 10) n++; return n; }
  focusEnd() { if (!this.root) return; this.root.focus(); this.curLine = this.lineOf(this.text.length); this.draw(); this.setSel(this.text.length, this.text.length); }

  // --- edits -------------------------------------------------------------------------
  commit(text, lo, hi, kind) {
    const now = Date.now();
    const sel = this.getSel() || { lo, hi };
    // Typing in a row merges into one undo step; anything else starts a new one.
    if (!(kind === 'type' && this.lastKind === 'type' && now - this.lastAt < 1200)) this.undo.push({ text: this.text, lo: sel.lo, hi: sel.hi });
    if (this.undo.length > 300) this.undo.shift();
    this.redo = []; this.lastKind = kind; this.lastAt = now;
    this.apply(text, lo, hi);
  }
  apply(text, lo, hi) {
    this.text = text;
    this.curLine = this.lineOf(hi);
    this.draw();
    this.setSel(lo, hi);
    if (this.props.onChange) this.props.onChange(text);
    this.updatePop();
  }
  history(dir) {
    const from = dir < 0 ? this.undo : this.redo, to = dir < 0 ? this.redo : this.undo;
    const st = from.pop(); if (!st) return;
    const sel = this.getSel() || { lo: 0, hi: 0 };
    to.push({ text: this.text, lo: sel.lo, hi: sel.hi });
    this.lastKind = '';
    this.apply(st.text, st.lo, st.hi);
  }
  replace(lo, hi, ins, kind) {
    const t = this.text.slice(0, lo) + ins + this.text.slice(hi), c = lo + ins.length;
    this.commit(t, c, c, kind);
  }
  // Format menu, ⌘B ⌘I ⌘⇧H: the command on the current selection.
  format(cmd) {
    const sel = this.getSel() || { lo: this.text.length, hi: this.text.length };
    const r = applyFormat(cmd, this.text, sel.lo, sel.hi);
    if (r.text === this.text && r.lo === sel.lo && r.hi === sel.hi) return;
    this.commit(r.text, r.lo, r.hi, 'format');
    if (this.root) this.root.focus();
  }

  onBeforeInput = e => {
    const t = e.inputType || '';
    if (t === 'insertCompositionText' || e.isComposing) return;     // the browser handles it; read back on compositionend
    if (t === 'historyUndo' || t === 'historyRedo') { e.preventDefault(); if (Date.now() - (this._histAt || 0) > 80) this.history(t === 'historyUndo' ? -1 : 1); return; }
    if (t === 'formatBold' || t === 'formatItalic' || t === 'formatStrikeThrough') { e.preventDefault(); this.format(t === 'formatBold' ? 'bold' : t === 'formatItalic' ? 'italic' : 'strike'); return; }
    e.preventDefault();
    let lo, hi;
    const tr = e.getTargetRanges ? e.getTargetRanges() : [];
    if (tr && tr[0]) { const a = this.offsetOf(tr[0].startContainer, tr[0].startOffset), b = this.offsetOf(tr[0].endContainer, tr[0].endOffset); if (a != null && b != null) { lo = Math.min(a, b); hi = Math.max(a, b); } }
    if (lo == null) { const s = this.getSel(); if (!s) return; lo = s.lo; hi = s.hi; }
    let ins = '';
    if (t === 'insertText' || t === 'insertReplacementText' || t === 'insertFromPaste' || t === 'insertFromDrop' || t === 'insertFromYank') ins = e.data != null ? e.data : (e.dataTransfer ? e.dataTransfer.getData('text/plain') : '');
    else if (t === 'insertParagraph' || t === 'insertLineBreak') ins = '\n';
    else if (!t.startsWith('delete')) return;
    ins = ins.replace(/\r\n?/g, '\n');
    // Return on a list line continues the list; on an empty list item it ends the list.
    if (ins === '\n' && lo === hi) {
      let s = lo; while (s > 0 && this.text.charCodeAt(s - 1) !== 10) s--;
      const f = formatLine(this.text.slice(s, this.text.indexOf('\n', lo) < 0 ? this.text.length : this.text.indexOf('\n', lo)));
      if (f.kind === 'bullet' || f.kind === 'task' || f.kind === 'quote') {
        const line = this.text.slice(s, lo);
        if (line.length <= f.prefix && lo - s === f.prefix) { this.commit(this.text.slice(0, s) + this.text.slice(lo), s, s, 'edit'); return; }
        ins = '\n' + (f.kind === 'task' ? line.slice(0, 2) + '[ ] ' : line.slice(0, f.prefix));
      }
    }
    this.replace(lo, hi, ins, t === 'insertText' && ins.length === 1 && ins !== ' ' ? 'type' : 'edit');
  };
  onCompositionEnd = () => {
    if (!this.root) return;
    const text = Array.prototype.map.call(this.root.childNodes, n => (n.textContent || '')).join('\n');
    const sel = this.getSel() || { lo: text.length, hi: text.length };
    if (text === this.text) return;
    this.undo.push({ text: this.text, lo: sel.lo, hi: sel.hi }); this.redo = []; this.lastKind = '';
    // Force a full redraw: the browser changed nodes behind our cache.
    Array.prototype.forEach.call(this.root.childNodes, n => { n._h = null; });
    this.apply(text, sel.lo, sel.hi);
  };
  onCopy = e => { const s = this.getSel(); if (!s || s.lo === s.hi) return; e.preventDefault(); e.clipboardData.setData('text/plain', this.text.slice(s.lo, s.hi)); };
  onCut = e => { const s = this.getSel(); if (!s || s.lo === s.hi) return; e.preventDefault(); e.clipboardData.setData('text/plain', this.text.slice(s.lo, s.hi)); this.replace(s.lo, s.hi, '', 'edit'); };
  onKeyDown = e => {
    const mod = IS_MAC ? e.metaKey : e.ctrlKey;
    const p = this.state.pop;
    if (p && p.items.length) {
      if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); const n = p.items.length; this.setState({ pop: Object.assign({}, p, { sel: (p.sel + (e.key === 'ArrowDown' ? 1 : n - 1)) % n }) }); return; }
      if (e.key === 'Enter' || e.key === 'Tab') { e.preventDefault(); this.pick(p.items[p.sel]); return; }
    }
    if (p && e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); this._dismissed = p.start; this.setState({ pop: null }); return; }
    if (mod && !e.altKey) {
      const k = e.key.toLowerCase();
      if (k === 'z') { e.preventDefault(); this._histAt = Date.now(); this.history(e.shiftKey ? 1 : -1); return; }
      if (k === 'y' && !IS_MAC) { e.preventDefault(); this._histAt = Date.now(); this.history(1); return; }
      // The Format menu's accelerators normally catch these first; this covers a plain browser.
      if (k === 'b' && !e.shiftKey) { e.preventDefault(); this.format('bold'); return; }
      if (k === 'i' && !e.shiftKey) { e.preventDefault(); this.format('italic'); return; }
      if (k === 'h' && e.shiftKey) { e.preventDefault(); this.format('highlight'); return; }
    }
    if (e.key === 'Escape' && this.props.onEscape) { e.preventDefault(); this.props.onEscape(); }
  };
  onMouseDown = e => {
    // A task's box toggles it, on lines the caret isn't on.
    const pf = e.target.closest && e.target.closest('.pfx-task');
    if (pf && !pf.parentNode.classList.contains('cur')) {
      e.preventDefault();
      const li = Array.prototype.indexOf.call(this.root.childNodes, pf.parentNode);
      const lines = this.lines(), line = lines[li], done = /^[-*] \[[xX]\]/.test(line);
      lines[li] = line.slice(0, 3) + (done ? ' ' : 'x') + line.slice(4);
      const at = lines.slice(0, li).reduce((m, l) => m + l.length + 1, 0);
      this.commit(lines.join('\n'), at + lines[li].length, at + lines[li].length, 'edit');
    }
  };

  selectionChanged() {
    if (!this.root || document.activeElement !== this.root) return;
    const s = this.getSel(); if (!s) return;
    const li = this.lineOf(s.hi);
    if (li !== this.curLine) {
      // The caret came from a line whose markers were hidden, so the browser placed it by the visible text.
      // If only markers follow it on the line (a closing ** or ]]), it belongs after them.
      if (s.lo === s.hi) {
        const lines = this.lines(), start = lines.slice(0, li).reduce((m, l) => m + l.length + 1, 0), line = lines[li] || '', at = s.hi - start;
        const tailIsMarkers = at < line.length && formatLine(line).runs.filter(r => r.end > at).every(r => r.marker);
        if (tailIsMarkers) s.lo = s.hi = start + line.length;
      }
      this.curLine = li; this.draw(); this.setSel(s.lo, s.hi);
    }
    this.updatePop();
  }
  onBlur = () => { this.curLine = -1; this.draw(); this.setState({ pop: null }); if (this.props.onFocusChange) this.props.onFocusChange(false); };
  onFocus = () => { if (this.props.onFocusChange) this.props.onFocusChange(true); const s = this.getSel(); if (s) { this.curLine = this.lineOf(s.hi); this.draw(); this.setSel(s.lo, s.hi); } };

  // --- [[ popover -----------------------------------------------------------------------
  updatePop() {
    const s = this.getSel();
    const open = s && s.lo === s.hi ? openInlineLink(this.text, s.hi) : null;
    if (!open || !this.props.suggest || this._dismissed === open.start) { if (!open) this._dismissed = null; if (this.state.pop) this.setState({ pop: null }); return; }
    const notes = this.props.suggest(open.query);
    const items = notes.concat(open.query ? [{ create: open.query }] : []);
    let top = 0, left = 0;
    const sel = window.getSelection();
    if (sel && sel.rangeCount && this.wrap) {
      const rr = sel.getRangeAt(0).getClientRects()[0] || sel.getRangeAt(0).getBoundingClientRect(), wr = this.wrap.getBoundingClientRect();
      const a = this.pointAt(open.start); let sr = rr;
      try { const r2 = document.createRange(); r2.setStart(a.node, a.off); r2.setEnd(a.node, a.off); sr = r2.getClientRects()[0] || rr; } catch (e) {}
      top = rr.bottom - wr.top + 8; left = Math.max(0, Math.min(sr.left - wr.left - 10, wr.width - 340));
    }
    const prev = this.state.pop;
    const keep = prev && prev.start === open.start && prev.query === open.query;
    this.setState({ pop: { start: open.start, end: open.end, query: open.query, items, sel: keep ? Math.min(prev.sel, items.length - 1) : 0, top, left } });
  }
  pick(item) {
    const p = this.state.pop; if (!p || !item) return;
    let id = item.id;
    if (item.create) { id = this.props.onNewNote ? this.props.onNewNote(item.create) : null; if (!id) return; }
    const done = completeInlineLink(this.text, { start: p.start, end: p.end }, id);
    this.setState({ pop: null });
    this.commit(done.text, done.caret, done.caret, 'edit');
    if (this.root) this.root.focus();
  }

  render() {
    const p = this.state.pop;
    return (
      <div ref={el => { this.wrap = el; }} style={{ position: 'relative' }}>
        <div
          ref={el => { this.root = el; }}
          className="sbx-ed"
          contentEditable
          suppressContentEditableWarning
          spellCheck
          role="textbox"
          aria-multiline="true"
          aria-label={this.props.label || 'Note text'}
          aria-autocomplete="list"
          aria-expanded={p ? 'true' : 'false'}
          aria-controls={p ? 'sbx-linkpop' : undefined}
          aria-activedescendant={p && p.items.length ? `sbx-linkopt-${p.sel}` : undefined}
          data-placeholder={this.props.placeholder || ''}
          style={this.props.style}
          onCompositionEnd={this.onCompositionEnd}
          onKeyDown={this.onKeyDown}
          onMouseDown={this.onMouseDown}
          onCopy={this.onCopy}
          onCut={this.onCut}
          onBlur={this.onBlur}
          onFocus={this.onFocus}
        />
        {p && (
          <div id="sbx-linkpop" role="listbox" aria-label="Link suggestions" onMouseDown={e => e.preventDefault()} style={{ position: 'absolute', top: p.top, left: p.left, zIndex: 20, width: 336, maxWidth: '100%', boxSizing: 'border-box', padding: 6, borderRadius: 12, background: 'rgba(var(--paper-rgb),.97)', backdropFilter: 'blur(24px)', WebkitBackdropFilter: 'blur(24px)', border: '1px solid rgba(var(--ink-rgb),.1)', boxShadow: '0 18px 40px rgba(var(--shadow-rgb-2),.18)', font: "400 13.5px 'Hanken Grotesk'", animation: 'rise .14s ease both' }}>
            {!p.items.length && <div style={{ padding: '9px 10px', color: 'var(--muted)' }}>Type a few letters of a note's title or its ID.</div>}
            {p.items.map((it, i) => {
              const on = i === p.sel;
              if (it.create) return (
                <div key="new" id={`sbx-linkopt-${i}`} role="option" aria-selected={on} onClick={() => this.pick(it)} onMouseEnter={() => this.setState({ pop: Object.assign({}, p, { sel: i }) })} style={{ padding: '9px 10px', borderRadius: 8, cursor: 'pointer', color: 'var(--ink-4)', background: on ? 'rgba(var(--accent-rgb),.10)' : 'transparent', borderTop: p.items.length > 1 ? '1px solid rgba(var(--ink-rgb),.07)' : 0, marginTop: p.items.length > 1 ? 4 : 0 }}>+ New note “{it.create.length > 30 ? it.create.slice(0, 29) + '…' : it.create}”</div>
              );
              return (
                <div key={it.id} id={`sbx-linkopt-${i}`} role="option" aria-selected={on} onClick={() => this.pick(it)} onMouseEnter={() => this.setState({ pop: Object.assign({}, p, { sel: i }) })} style={{ display: 'flex', gap: 10, alignItems: 'baseline', padding: '9px 10px', borderRadius: 8, cursor: 'pointer', background: on ? 'rgba(var(--accent-rgb),.10)' : 'transparent' }}>
                  <span style={{ font: "600 11px 'Hanken Grotesk'", fontVariantNumeric: 'tabular-nums', color: 'var(--accent)', minWidth: 30 }}>{it.id}</span>
                  <span style={{ flex: 1, minWidth: 0, overflow: 'hidden', textOverflow: 'ellipsis', whiteSpace: 'nowrap', color: 'var(--ink)' }}>{it.title}</span>
                  {on && <span aria-hidden="true" style={{ font: "600 11px 'Hanken Grotesk'", fontVariantNumeric: 'tabular-nums', border: '1px solid rgba(var(--ink-rgb),.18)', borderRadius: 4, padding: '0 5px', color: 'var(--ink-4)' }}>↩</span>}
                </div>
              );
            })}
          </div>
        )}
      </div>
    );
  }
}
