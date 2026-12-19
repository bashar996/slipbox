import React from 'react';
import { sx } from '../sx.js';

// The floating note that ⌥Space opens over any app (D6). Its own small page in its own window; the main
// process files the slip. Return saves, Shift-Return starts a new line, esc closes.
export class QuickCapture extends React.Component {
  state = { text: '', page: null, shortcut: '⌥Space', saving: false };
  ref = React.createRef();
  componentDidMount() {
    document.documentElement.classList.add('qc-page');
    const b = window.slipbox;
    if (b && b.onCaptureOpen) this._off = b.onCaptureOpen(ctx => { this.setState({ text: ctx.text || '', page: ctx.page, shortcut: ctx.shortcut || this.state.shortcut, saving: false }); setTimeout(() => this.ref.current && this.ref.current.focus(), 30); });
    this._key = e => { if (e.key === 'Escape') { e.preventDefault(); this.close(); } };
    window.addEventListener('keydown', this._key);
  }
  componentWillUnmount() { if (this._off) this._off(); window.removeEventListener('keydown', this._key); }
  close() { this.setState({ text: '' }); const b = window.slipbox; if (b && b.captureClose) b.captureClose(); }
  async save() {
    const t = this.state.text.trim(); if (!t || this.state.saving) return;
    this.setState({ saving: true });
    const b = window.slipbox; if (b && b.captureSave) await b.captureSave(t, this.state.page);
    this.setState({ text: '', saving: false });
  }
  render() {
    const { text, page } = this.state, can = !!text.trim();
    return (
      <div role="dialog" aria-label="Fleeting note" className="qc">
        <div style={sx('display:flex;gap:12px;align-items:flex-start')}>
          <span aria-hidden="true" style={sx('flex:none;margin-top:9px;width:18px;height:14px;border:1.6px solid var(--ink-3);border-radius:3px;box-sizing:border-box')} />
          <textarea ref={this.ref} autoFocus value={text} rows={1} aria-label="Fleeting note" placeholder="What's on your mind?"
            onChange={e => this.setState({ text: e.target.value })}
            onKeyDown={e => { if (e.key === 'Enter' && !e.shiftKey && !e.nativeEvent.isComposing) { e.preventDefault(); this.save(); } }}
            onDragOver={e => e.preventDefault()}
            style={sx("flex:1;field-sizing:content;max-height:120px;resize:none;border:0;outline:0;background:transparent;padding:0;font:500 24px/1.3 'Newsreader';color:var(--ink)")} />
        </div>
        {page && <div style={sx('display:flex;align-items:center;gap:8px;background:rgba(var(--blue-rgb),.10);border-radius:8px;padding:7px 10px;font-size:13px;color:var(--ink-3)')}>
          <span aria-hidden="true">◍</span>
          <span style={sx('flex:1;min-width:0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis')}>From {page.app}: “{page.title}”, {page.host}</span>
          <button onClick={() => this.setState({ page: null })} aria-label="Don't keep the page" title="Don't keep the page" style={sx('background:transparent;border:0;cursor:pointer;color:var(--ink-4);font-size:14px')}>×</button>
        </div>}
        <div style={sx('display:flex;justify-content:space-between;align-items:center;font-size:12.5px;color:var(--ink-4)')}>
          <span>Goes to the inbox</span>
          <span style={sx('display:flex;gap:6px;align-items:center')}>
            <button onClick={() => this.save()} disabled={!can} className="qc-key" style={sx(`opacity:${can ? 1 : .45}`)}><kbd>↩</kbd> Save</button>
            <button onClick={() => this.close()} className="qc-key"><kbd>esc</kbd> Close</button>
          </span>
        </div>
      </div>
    );
  }
}
