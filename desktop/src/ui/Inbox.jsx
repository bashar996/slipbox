import React from 'react';
import { sx } from '../sx.js';
import { PAPER, GLASS } from './common.js';

const STEP_ROW = 'display:grid;grid-template-columns:28px minmax(0,1fr);gap:14px';
const dotStyle = (bg, fg) => sx(`width:26px;height:26px;border-radius:50%;background:${bg};color:${fg};border:1.5px solid var(--ink);box-sizing:border-box;display:grid;place-items:center;font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;transition:background .2s`);
const Q = ({ children }) => <div style={sx("font:500 22px/1.25 'Newsreader'")}>{children}</div>;
const Sub = ({ children }) => <div style={sx('font-size:13px;color:var(--ink-4)')}>{children}</div>;

function Process({ v }) {
  const { P, L } = v;
  return (
    <div style={sx(`padding:${L.pagePad};max-width:760px;margin:0 auto;box-sizing:border-box;display:flex;flex-direction:column;gap:26px;animation:settle .42s cubic-bezier(.22,.8,.24,1) both`)}>
      <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap')}>
        <div style={sx('display:flex;align-items:center;gap:10px')}>{P.mobileBack && <button onClick={P.back} style={sx("min-height:40px;background:transparent;border:0;font:600 13px 'Hanken Grotesk';color:var(--ink-4);cursor:pointer;padding:0 4px")}>‹ Inbox</button>}<span style={sx("font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted)")}>Processing {P.pos} of {P.total}</span></div>
        <button onClick={P.discard} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:7px 11px;min-height:34px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-4);cursor:pointer")}>Discard: not useful</button>
      </div>
      <div style={sx("background:var(--hl);border-radius:6px;padding:14px 16px;font:400 17px/1.4 'Newsreader';box-shadow:0 6px 18px rgba(var(--shadow-rgb-3),.10);overflow-wrap:anywhere")}>{P.slip}</div>
      <div style={sx(STEP_ROW)}>
        <div style={dotStyle(P.s1bg, P.s1fg)}>1</div>
        <div style={sx('display:flex;flex-direction:column;gap:10px;min-width:0')}><Q>What's the idea, in your own words?</Q><Sub>Write it for someone who hasn't read the source. One idea per note.</Sub>
          <input value={P.title} onChange={P.onTitle} placeholder="State it as a claim" style={sx("background:var(--surface);border:1px solid var(--rule);border-radius:10px;padding:11px 14px;font:500 18px 'Newsreader';outline:0;min-width:0")} />
          <textarea value={P.body} onChange={P.onBody} placeholder="Explain it. Why is it true? What does it change about what you already know?" style={sx("field-sizing:content;min-height:110px;resize:none;background:var(--surface);border:1px solid var(--rule);border-radius:10px;padding:12px 14px;font:400 17px/1.55 'Newsreader';outline:0")} />
          {P.copied && <div style={sx('font-size:12.5px;color:var(--accent)')}>This repeats the slip word for word. Say it differently; that's where the understanding happens.</div>}
        </div>
      </div>
      <div style={sx(STEP_ROW)}>
        <div style={dotStyle(P.s2bg, P.s2fg)}>2</div>
        <div style={sx('display:flex;flex-direction:column;gap:10px;min-width:0')}><Q>Which note does this follow?</Q><Sub>File it behind the note it builds on. It takes the next ID in that sequence, permanently.</Sub>
          <input value={P.q} onChange={P.onQ} placeholder="Search by ID or words…" style={sx('background:rgba(var(--glass),.7);border:1px solid var(--rule);border-radius:8px;padding:9px 12px;font-size:14px;outline:0;min-width:0')} />
          <div style={sx('display:grid;grid-template-columns:repeat(auto-fill,minmax(180px,1fr));gap:10px')}>
            {P.cands.map(c => (
              <div key={c.id} onClick={c.pick} style={sx(`border:${c.border};background:${c.bg};border-radius:10px;padding:10px 12px;display:flex;flex-direction:column;gap:4px;cursor:pointer`)}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>after {c.id}</span><span style={sx('font-size:13.5px;line-height:1.3')}>{c.title}</span><span style={sx(`font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:${c.becColor}`)}>becomes {c.becomes}</span></div>
            ))}
          </div>
        </div>
      </div>
      {P.needLinks && (
        <div style={sx(STEP_ROW)}>
          <div style={dotStyle(P.s3bg, P.s3fg)}>3</div>
          <div style={sx('display:flex;flex-direction:column;gap:10px;min-width:0')}><Q>What else does it connect to, and why?</Q><Sub>At least one link. A sentence on why it's interesting turns a link into a thought.</Sub>
            {P.links.map(l => (
              <div key={l.id} style={sx(`background:var(--surface);border:1px solid ${l.border};border-radius:10px;padding:10px 12px;display:flex;flex-direction:column;gap:4px`)}><div style={sx('display:flex;gap:8px;align-items:baseline')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{l.id}</span><span style={sx('font-weight:600;font-size:13.5px;flex:1')}>{l.title}</span><button onClick={l.remove} aria-label="Remove link" style={sx('background:transparent;border:0;color:var(--faint);cursor:pointer;font-size:15px')}>×</button></div><textarea value={l.reason} onChange={l.setReason} placeholder="Why is this link interesting?" rows={1} style={sx("field-sizing:content;resize:none;border:0;outline:0;background:transparent;padding:0;font:italic 400 14.5px/1.35 'Newsreader'")} /></div>
            ))}
            <select value="" onChange={P.addLink} style={sx('align-self:flex-start;max-width:100%;background:rgba(var(--glass),.6);border:1px dashed rgba(var(--ink-rgb),.25);border-radius:8px;padding:9px 10px;font-size:13px;color:var(--ink-4);cursor:pointer')}><option value="">+ Link to a note…</option>{P.linkOpts.map(o => <option key={o.id} value={o.id}>{o.label}</option>)}</select>
          </div>
        </div>
      )}
      {P.firstNote && <div style={sx('font-size:13px;color:var(--ink-4);padding-left:42px')}>This will be your first permanent note, so there's nothing to link to yet. That's fine.</div>}
      <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap;border-top:1px solid rgba(var(--ink-rgb),.08);padding-top:18px')}>
        <span style={sx(`font-size:13px;color:${P.hintColor}`)}>{P.hint}</span>
        <button onClick={P.file} disabled={P.disabled} style={sx(`background:var(--ink);color:var(--paper);border:0;border-radius:10px;padding:11px 18px;min-height:44px;font:600 14px 'Hanken Grotesk';cursor:pointer;opacity:${P.btnOpacity};transition:opacity .2s`)}>File as <span style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums")}>{P.newId}</span></button>
      </div>
    </div>
  );
}

// Sort (D5): the slip-box outline as drop targets. On a note: file under it; with ⌥: link to it.
function SortTree({ v }) {
  const S = v.SORT, row = r => (
    <div key={r.id || 'top'} data-sort-row={r.id || 'top'} onDragOver={r.over} onDragLeave={r.leave} onDrop={r.drop} style={sx(`display:flex;align-items:baseline;gap:10px;padding:7px 12px 7px ${12 + r.pad}px;border-radius:10px;border:1.5px solid ${r.target ? 'var(--accent)' : 'transparent'};background:${r.target ? 'rgba(var(--accent-rgb),.08)' : 'transparent'};transition:background .12s`)}>
      <span style={sx("flex:none;min-width:28px;font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{r.id || '+'}</span>
      <span style={sx(`flex:1;min-width:0;font:400 17px/1.3 'Newsreader';color:${r.id ? 'var(--ink)' : 'var(--ink-4)'};font-style:${r.id ? 'normal' : 'italic'}`)}>{r.title}</span>
      {r.target && <span style={sx("flex:none;font:600 12px 'Hanken Grotesk';color:var(--accent)")}>{r.label}</span>}
    </div>
  );
  return (
    <section aria-label="Slip-box: drop slips here" style={sx('padding:22px 22px 30px;display:flex;flex-direction:column;gap:2px')}>
      <div style={sx('display:flex;justify-content:space-between;align-items:baseline;gap:10px;padding:0 12px 10px')}><span style={sx("font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted)")}>Slip-box</span><span style={sx('font-size:12.5px;color:var(--ink-4)')}>Drop on a note to file under it · hold ⌥ to link</span></div>
      {S.rows.map(row)}
      {row(S.top)}
    </section>
  );
}

export function InboxView({ v }) {
  const { P, L } = v;
  return (
    <div style={sx(`flex:1;min-height:0;display:grid;grid-template-columns:${L.twoCols};gap:14px;overflow:${L.scrollOuter};align-content:start;grid-auto-rows:${L.rows}`)}>
      <aside style={sx(`display:${P.listDisplay};min-height:0;overflow:${L.panelOverflow};padding:20px 16px;flex-direction:column;gap:10px;${GLASS}`)}>
        <div style={sx('display:flex;flex-direction:column;gap:8px;padding:0 4px 8px')}><div style={sx('display:flex;justify-content:space-between;align-items:center;gap:8px')}><span style={sx("font:600 15px 'Hanken Grotesk'")}>Inbox · {v.inboxCount}</span>
          <div role="radiogroup" aria-label="Inbox mode" style={sx('display:flex;gap:2px;padding:3px;border-radius:9px;background:rgba(var(--ink-rgb),.06)')}>{v.modes.map(m => <button key={m.key} role="radio" aria-checked={m.on} onClick={m.pick} style={sx(`border:0;border-radius:7px;padding:4px 11px;min-height:26px;font:${m.on ? 600 : 500} 12.5px 'Hanken Grotesk';cursor:pointer;background:${m.on ? 'rgba(var(--paper-rgb),.95)' : 'transparent'};color:${m.on ? 'var(--ink)' : 'var(--ink-4)'};box-shadow:${m.on ? '0 1px 3px rgba(var(--shadow-rgb),.12)' : 'none'}`)}>{m.label}</button>)}</div></div><span style={sx('font-size:12.5px;line-height:1.45;color:var(--ink-4)')}>Fleeting notes are reminders, not knowledge. Process each within a day or two, or let it go.</span></div>
        <div role="listbox" aria-label="Slips" aria-multiselectable={v.sortMode || undefined} style={sx('display:flex;flex-direction:column;gap:10px')}>
        {v.fleet.map(f => (
          <div key={f.key} data-slip={f.key} role="option" aria-selected={v.sortMode ? f.selected : undefined} tabIndex={0} onClick={f.click} onKeyDown={f.keyDown} onContextMenu={f.menu} draggable={f.draggable} onDragStart={f.drag} className="hv-lift" style={sx(`background:${f.bg};border-radius:6px;padding:12px 14px;display:flex;flex-direction:column;gap:6px;cursor:${f.draggable ? 'grab' : 'pointer'};box-shadow:${f.ring};transition:box-shadow .2s ease,background-color .2s ease,transform .2s ease;animation:rise .4s cubic-bezier(.2,.75,.2,1) both;animation-delay:${f.delay}`)}><div style={sx('display:flex;gap:9px;align-items:baseline')}><span aria-hidden="true" style={sx('flex:none;width:12px;text-align:center;font-size:12px;color:var(--ink-4)')}>{f.glyph}</span><div style={sx("font:400 15px/1.35 'Newsreader';overflow-wrap:anywhere;flex:1")}>{f.text}</div></div><div style={sx("display:flex;justify-content:space-between;gap:8px;font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--ink-4);padding-left:21px")}><span>{f.origin}{f.hasDraft && <span style={sx('color:var(--accent)')}> · {f.draftText}</span>}</span><span style={sx(`color:${f.agoColor}`)}>{f.agoText}</span></div></div>
        ))}
        </div>
        {v.sortMode && !v.inboxEmpty && <span style={sx('margin-top:auto;padding:8px 4px 0;font-size:12px;line-height:1.45;color:var(--muted)')}>{v.SORT.selCount > 1 ? `${v.SORT.selCount} selected. Drag them together.` : 'Select several with ⌘-click, then drag them together.'} Hold ⌥ to link instead of file. Right-click for File Under… without dragging.</span>}
        {v.inboxEmpty && <div style={sx('display:flex;flex-direction:column;gap:6px;padding:8px 4px')}><span style={sx("font:italic 400 17px/1.4 'Newsreader';color:var(--ink-3)")}>Inbox zero.</span><span style={sx('font-size:12.5px;color:var(--ink-4)')}>Go read something. Press N when a thought arrives.</span></div>}
      </aside>
      <main style={sx(`min-height:0;overflow:${L.panelOverflow};${PAPER}`)}>
        {v.sortMode && <SortTree v={v} />}
        {!v.sortMode && P.none && <div style={sx("min-height:280px;display:grid;place-items:center;padding:40px;text-align:center;font:italic 400 18px/1.5 'Newsreader';color:var(--ink-4)")}>Pick a slip to process it.</div>}
        {!v.sortMode && P.active && <Process v={v} />}
      </main>
    </div>
  );
}
