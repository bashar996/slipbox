import React from 'react';
import { sx } from '../sx.js';
import { Icon } from './icons.jsx';
import { PAPER, GLASS } from './common.js';

const ARROW = 'width:30px;height:28px;background:rgba(var(--glass),.6);border:1px solid var(--rule);border-radius:6px;cursor:pointer;display:grid;place-items:center;color:var(--ink-4)';

function Row({ it }) {
  if (it.isNote) return (
    <section style={sx('display:grid;grid-template-columns:minmax(0,1fr) auto;gap:12px;align-items:start')}>
      <div style={sx('display:flex;flex-direction:column;gap:8px;min-width:0')}><div style={sx('display:flex;gap:10px;align-items:baseline')}><a onClick={it.go} style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums")}>{it.id}</a><span style={sx("font:500 20px/1.25 'Newsreader'")}>{it.title}</span></div>{it.paras.map((pp, i) => <p key={i} style={sx("margin:0;font:400 16.5px/1.62 'Newsreader';color:var(--ink-1);text-wrap:pretty;overflow-wrap:anywhere")}>{pp.t}</p>)}</div>
      <div style={sx('display:flex;flex-direction:column;gap:2px;opacity:.75')}><button onClick={it.up} title="Move up" aria-label="Move up" style={sx(ARROW)}><Icon n="chevronUp" s={13} w={2.2} /></button><button onClick={it.down} title="Move down" aria-label="Move down" style={sx(ARROW)}><Icon n="chevronDown" s={13} w={2.2} /></button><button onClick={it.remove} title="Remove from draft" aria-label="Remove from draft" style={sx('width:30px;height:28px;display:grid;place-items:center;background:transparent;border:0;cursor:pointer;color:var(--muted)')}><Icon n="close" s={13} w={2.2} /></button></div>
    </section>
  );
  if (it.isBridge) return (
    <div style={sx('display:grid;grid-template-columns:minmax(0,1fr) auto;gap:12px;align-items:start;padding:10px 12px;border-radius:10px;background:rgba(var(--hl-rgb),.28);border:1px dashed rgba(var(--gold-rgb),.45)')}>
      <div style={sx('display:flex;flex-direction:column;gap:4px')}><span style={sx("font:600 10px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted)")}>Bridge · draft text, not a note</span><textarea value={it.text} onChange={it.onText} placeholder="Write the sentence that gets the reader from one note to the next." style={sx("field-sizing:content;min-height:44px;resize:none;border:0;outline:0;background:transparent;padding:0;font:400 16px/1.55 'Newsreader'")} /></div>
      <button onClick={it.remove} aria-label="Remove bridge" style={sx('display:grid;place-items:center;background:transparent;border:0;cursor:pointer;color:var(--muted)')}><Icon n="close" s={13} w={2.2} /></button>
    </div>
  );
  if (it.isGap) return <div style={sx('display:flex;align-items:center;gap:10px;flex-wrap:wrap;font-size:12.5px;color:var(--accent)')}><span style={sx('flex:1;min-width:30px;border-top:1px dashed rgba(var(--accent-rgb),.4)')} /><span>{it.gapText}</span><a onClick={it.addBridge} style={sx('font-weight:600')}>Write a bridge</a><span style={sx('flex:1;min-width:30px;border-top:1px dashed rgba(var(--accent-rgb),.4)')} /></div>;
  if (it.isGone) return <div style={sx('display:flex;justify-content:space-between;align-items:center;padding:10px 12px;border-radius:10px;border:1px dashed rgba(var(--ink-rgb),.18);font-size:13px;color:var(--muted)')}><span><span style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums;text-decoration:line-through")}>{it.id}</span> was deleted from the slip-box.</span><a onClick={it.remove}>Remove</a></div>;
  return null;
}

export function ProjectsView({ v }) {
  const { PR, L } = v;
  return (
    <div style={sx(`flex:1;min-height:0;display:grid;grid-template-columns:${L.twoCols};gap:14px;overflow:${L.scrollOuter};align-content:start;grid-auto-rows:${L.rows}`)}>
      <aside style={sx(`min-height:0;overflow:${L.panelOverflow};padding:20px 14px;display:flex;flex-direction:column;gap:6px;${GLASS}`)}>
        <div style={sx('display:flex;flex-direction:column;gap:4px;padding:0 6px 10px')}><span style={sx("font:600 15px 'Hanken Grotesk'")}>Projects</span><span style={sx('font-size:12.5px;line-height:1.45;color:var(--ink-4)')}>Never start from a blank page. Pull notes in, put them in order, then bridge the gaps.</span></div>
        {v.projList.map(p => <div key={p.key} onClick={p.go} className="hv-w55" style={sx(`padding:10px;border-radius:10px;cursor:pointer;background:${p.bg};box-shadow:${p.shadow};display:flex;flex-direction:column;gap:3px`)}><span style={sx("font:600 10.5px 'Hanken Grotesk';letter-spacing:.06em;text-transform:uppercase;color:var(--muted)")}>{p.kind} · {p.count} notes</span><span style={sx("font:500 16px/1.25 'Newsreader'")}>{p.title}</span></div>)}
        <div style={sx('display:flex;gap:6px;margin-top:8px')}><input value={v.projDraft} onChange={v.onProjDraft} onKeyDown={v.onProjKey} placeholder="New project title…" style={sx('flex:1;min-width:0;background:rgba(var(--glass),.7);border:1px solid var(--edge);border-radius:8px;padding:8px 9px;font-size:13.5px;outline:0')} /><button className="sb-primary" onClick={v.addProject} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:8px 11px;font:600 12.5px 'Hanken Grotesk';cursor:pointer")}>Add</button></div>
      </aside>
      <main style={sx(`min-height:0;overflow:${L.panelOverflow};${PAPER}`)}>
        {PR.none && <div style={sx("min-height:280px;display:grid;place-items:center;padding:40px;text-align:center;font:italic 400 18px/1.5 'Newsreader';color:var(--ink-4)")}>Start a project when a cluster of notes wants to become something.</div>}
        {PR.has && (
          <div style={sx(`padding:${L.pagePad};max-width:720px;margin:0 auto;box-sizing:border-box;display:flex;flex-direction:column;gap:22px;animation:settle .42s cubic-bezier(.22,.8,.24,1) both`)}>
            <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap')}>
              <div style={sx('display:flex;gap:8px;align-items:center')}><select value={PR.kind} onChange={PR.onKind} style={sx("background:transparent;border:1px solid var(--edge);border-radius:6px;padding:4px 6px;font:600 10.5px 'Hanken Grotesk';letter-spacing:.06em;text-transform:uppercase;color:var(--ink-3)")}>{PR.kinds.map(k => <option key={k.k} value={k.k}>{k.k}</option>)}</select><span style={sx('font-size:12px;color:var(--muted)')}>{PR.meta}</span></div>
              <div style={sx('display:flex;gap:6px;flex-wrap:wrap')}><button onClick={PR.copyMd} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:6px 10px;font:500 12px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>Copy Markdown</button><button className="sb-primary" onClick={PR.exportMd} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:6px 11px;font:600 12px 'Hanken Grotesk';cursor:pointer")}>Export .md</button></div>
            </div>
            <textarea value={PR.title} onChange={PR.onTitle} placeholder="Working title" rows={1} style={sx(`field-sizing:content;resize:none;border:0;outline:0;background:transparent;padding:0;margin:0;font:500 ${L.titleSize}/1.15 'Newsreader';letter-spacing:-.01em`)} />
            {PR.rows.map(it => <Row key={it.key} it={it} />)}
            {PR.empty && <div style={sx("font:italic 400 17px/1.5 'Newsreader';color:var(--ink-4)")}>No notes yet. Pull some in below, or from any note's side panel.</div>}
            <div style={sx('display:flex;gap:8px;flex-wrap:wrap;align-items:center;border-top:1px solid rgba(var(--ink-rgb),.08);padding-top:16px')}>
              <select value="" onChange={PR.add} style={sx('max-width:100%;background:rgba(var(--glass),.6);border:1px dashed rgba(var(--ink-rgb),.25);border-radius:8px;padding:8px 10px;font-size:13px;color:var(--ink-4);cursor:pointer')}><option value="">+ Pull in a note…</option>{PR.opts.map(o => <option key={o.id} value={o.id}>{o.label}</option>)}</select>
              <button onClick={PR.addBridgeEnd} style={sx("background:transparent;border:1px dashed rgba(var(--gold-rgb),.6);border-radius:8px;padding:8px 10px;font:500 13px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>+ Bridge</button>
              <button onClick={PR.del} style={sx("margin-left:auto;background:transparent;border:0;font:500 12.5px 'Hanken Grotesk';color:var(--accent);cursor:pointer")}>Delete project</button>
            </div>
          </div>
        )}
      </main>
    </div>
  );
}
