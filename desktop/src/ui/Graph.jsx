import React from 'react';
import { sx } from '../sx.js';
import { GLASS, LABEL } from './common.js';

const SEG = 'display:flex;gap:2px;padding:3px;border-radius:10px;background:rgba(var(--ink-rgb),.05)';

export function GraphView({ v }) {
  const { G, L } = v;
  if (G.none) return <main style={sx("flex:1;display:grid;place-items:center;padding:40px;text-align:center;background:rgba(var(--paper-rgb),.84);border-radius:20px;border:1px solid rgba(var(--glass),.78);font:italic 400 18px/1.5 'Newsreader';color:var(--ink-4)")}>Nothing to map yet. The graph grows as you file and link notes.</main>;
  return (
    <div style={sx(`flex:1;min-height:0;display:grid;grid-template-columns:${L.graphCols};gap:14px;overflow:${L.scrollOuter};align-content:start;grid-auto-rows:${L.rows}`)}>
      <main style={sx(`min-height:${L.graphMinH};display:flex;flex-direction:column;background:rgba(var(--paper-rgb),.7);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border:1px solid rgba(var(--glass),.78);box-shadow:inset 0 1px 0 rgba(var(--glass),.9),0 16px 44px rgba(var(--shadow-rgb),.09);border-radius:20px;overflow:hidden`)}>
        <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap;padding:12px 16px;border-bottom:1px solid rgba(var(--ink-rgb),.07)')}>
          <div style={sx(SEG)}>{G.modes.map(m => <button key={m.label} onClick={m.pick} style={sx(`border:0;border-radius:8px;padding:6px 11px;min-height:32px;font:600 12.5px 'Hanken Grotesk';background:${m.bg};color:${m.color};cursor:pointer`)}>{m.label}</button>)}</div>
          {G.showDepth && <div style={sx(SEG)}>{G.depths.map(m => <button key={m.label} onClick={m.pick} style={sx(`border:0;border-radius:8px;padding:6px 10px;min-height:32px;font:600 12px 'Hanken Grotesk';background:${m.bg};color:${m.color};cursor:pointer`)}>{m.label}</button>)}</div>}
        </div>
        <div onClick={G.clear} style={sx(`position:relative;flex:${L.graphFlex};min-height:${L.graphMinH};margin:8px;background-image:radial-gradient(rgba(var(--ink-rgb),.10) 1px,transparent 1px);background-size:22px 22px;border-radius:14px`)}>
          <div style={sx('position:absolute;inset:6% 7% 10%')}>
            {G.edgesEl}
            <div style={sx('position:absolute;inset:0;z-index:1;pointer-events:none')}>
              {G.nodes.map(n => n.hasLabel && <span key={n.id} style={sx(`opacity:${n.op};position:absolute;left:${n.left};top:${n.top};transform:${n.labelTf};z-index:${n.labelZ};width:max-content;max-width:${n.labelMax};text-align:${n.labelAlign};font:500 12px/1.25 'Newsreader';color:var(--ink-1);background:${n.labelBg};padding:2px 6px;border-radius:5px;box-shadow:0 1px 3px rgba(var(--shadow-rgb),.08);transition:left .4s ease,top .4s ease`)}>{n.label}</span>)}
            </div>
            <div style={sx('position:absolute;inset:0;z-index:2;pointer-events:none')}>
              {G.nodes.map(n => (
                <div key={n.id} onClick={n.pick} onDoubleClick={n.open} title={n.fullTitle} role="button" tabIndex={0} onKeyDown={e => { if (e.key === 'Enter') n.open(e); else if (e.key === ' ') { e.preventDefault(); n.pick(e); } }} aria-label={n.fullTitle + (n.dim ? ', filtered out' : '')} data-dim={n.dim ? '1' : '0'} style={sx(`opacity:${n.op};position:absolute;left:${n.left};top:${n.top};transform:${n.tf};z-index:${n.z};display:flex;flex-direction:column;align-items:center;gap:4px;cursor:pointer;pointer-events:auto;transition:left .4s ease,top .4s ease,opacity .2s ease`)}>
                  <span style={sx(`width:${n.size};height:${n.size};border-radius:50%;background:${n.bg};border:1.5px ${n.bstyle} ${n.border};box-sizing:border-box;box-shadow:0 0 0 3px rgba(var(--paper-rgb),.9),0 2px 6px rgba(var(--shadow-rgb),.15)`)} />
                  <span style={sx(`font:600 10.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:${n.idColor};background:rgba(var(--paper-rgb),.9);padding:0 4px;border-radius:3px`)}>{n.id}</span>
                </div>
              ))}
            </div>
          </div>
          {G.lonely && <div style={sx("position:absolute;left:50%;bottom:18%;transform:translateX(-50%);font:italic 400 15px/1.4 'Newsreader';color:var(--ink-4);text-align:center;max-width:280px")}>No connections yet. Link it to something, or continue the thought.</div>}
        </div>
      </main>
      <aside style={sx(`min-height:0;overflow:${L.panelOverflow};padding:20px 18px;display:flex;flex-direction:column;gap:20px;font-size:13px;${GLASS}`)}>
        <section style={sx('display:flex;flex-direction:column;gap:8px')}>
          <span style={sx(LABEL)}>Selected</span>
          <div style={sx('display:flex;gap:8px;align-items:baseline')}><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{G.selId}</span><span style={sx("font:500 17px/1.25 'Newsreader'")}>{G.selTitle}</span></div>
          <p style={sx("margin:0;font:400 14px/1.5 'Newsreader';color:var(--ink-3)")}>{G.selExcerpt}</p>
          <span style={sx('font-size:12px;color:var(--muted)')}>{G.selStats}</span>
          <div style={sx('display:flex;gap:8px;flex-wrap:wrap;margin-top:4px')}><button className="sb-primary" onClick={G.open} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:7px 12px;min-height:34px;font:600 12.5px 'Hanken Grotesk';cursor:pointer")}>Open note</button>{G.canCenter && <button onClick={G.recenter} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.18);border-radius:8px;padding:7px 12px;min-height:34px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>Center here</button>}</div>
          <span style={sx('font-size:11.5px;color:var(--muted)')}>Tip: double-click a node to open it.</span>
        </section>
        <Filters F={G.filter} />
        <section style={sx('display:flex;flex-direction:column;gap:8px')}>
          <span style={sx(LABEL)}>Legend</span>
          <span style={sx('display:flex;gap:10px;align-items:center')}><span style={sx('width:26px;border-top:1.5px dashed var(--edge)')} />Link with a reason, no type</span>
          <span style={sx('display:flex;gap:10px;align-items:center')}><span style={sx('width:26px;border-top:1.5px dotted var(--edge)')} />Link without a reason</span>
          <span style={sx('display:flex;gap:10px;align-items:center')}><span style={sx('width:10px;height:10px;border-radius:50%;border:1.5px dashed var(--faint);margin:0 8px')} />Island</span>
          <span style={sx('display:flex;gap:10px;align-items:center')}><span style={sx('width:10px;height:10px;border-radius:50%;border:1.5px solid var(--ink);opacity:.22;margin:0 8px')} />Filtered out (dimmed)</span>
        </section>
        {G.hasIslands && (
          <section style={sx('display:flex;flex-direction:column;gap:6px')}>
            <span style={sx(LABEL)}>Islands · {G.islandCount}</span>
            {G.islands.map(x => <div key={x.id} onClick={x.pick} className="hv-w55" style={sx('display:flex;gap:8px;padding:4px 6px;margin:0 -6px;border-radius:6px;cursor:pointer')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{x.id}</span><span>{x.title}</span></div>)}
          </section>
        )}
      </aside>
    </div>
  );
}

// D8 Graph filters. Toggle buttons (aria-pressed) for Show and Links; a radio group for Around.
// Every chip is a real button, so the whole bar works from the keyboard and VoiceOver.
const CHIP = 'display:inline-flex;align-items:center;gap:7px;border-radius:8px;padding:5px 9px;min-height:28px;font:500 12px \'Hanken Grotesk\';cursor:pointer';
const chip = on => sx(`${CHIP};border:1px solid var(--edge);background:${on ? 'var(--sel-fill)' : 'transparent'};color:${on ? 'var(--sel-label)' : 'var(--ink-4)'}`);
function Filters({ F }) {
  const group = (label, kids) => (
    <div style={sx('display:flex;flex-direction:column;gap:6px')}>
      <span style={sx('font:600 11px \'Hanken Grotesk\';color:var(--ink-3)')}>{label}</span>
      <div style={sx('display:flex;flex-wrap:wrap;gap:5px')}>{kids}</div>
    </div>
  );
  return (
    <section aria-label="Graph filters" style={sx('display:flex;flex-direction:column;gap:10px')}>
      <div style={sx('display:flex;justify-content:space-between;align-items:baseline;gap:8px')}>
        <span style={sx(LABEL)}>Filters</span>
        {F.active && <span role="status" style={sx('font-size:12px;color:var(--ink-3)')}>{F.count}</span>}
      </div>
      {group('Show', F.show.map(c => <button key={c.key} aria-pressed={c.on} onClick={c.toggle} style={chip(c.on)}>{c.on && <span aria-hidden="true">✓</span>}{c.label}</button>))}
      {group('Links', F.edges.map(c => (
        <button key={c.key} aria-pressed={c.on} aria-label={`${c.label} links`} data-kind={c.key} onClick={c.toggle} style={chip(c.on)}>
          <span aria-hidden="true" className={c.on ? 'on-chip' : undefined} style={sx(`width:18px;border-top:2px ${c.line} ${c.color};opacity:${c.on ? 1 : .35}`)} />{c.label}
        </button>
      )))}
      <div role="radiogroup" aria-label="Around" style={sx('display:flex;flex-direction:column;gap:6px')}>
        <span style={sx('font:600 11px \'Hanken Grotesk\';color:var(--ink-3)')}>Around</span>
        <div style={sx('display:flex;flex-wrap:wrap;gap:5px')}>
          {F.around.map(c => <button key={c.key} role="radio" aria-checked={c.on} onClick={c.pick} style={chip(c.on)}>{c.label}</button>)}
        </div>
      </div>
      {F.active && <button onClick={F.clear} style={sx("align-self:flex-start;background:transparent;border:0;padding:2px 0;font:600 12.5px 'Hanken Grotesk';color:var(--accent);cursor:pointer")}>Clear filters</button>}
    </section>
  );
}
