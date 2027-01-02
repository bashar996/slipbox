import React from 'react';
import { sx } from '../sx.js';
import { Icon } from './icons.jsx';
import { PAPER, H_SECTION } from './common.js';

const Head = ({ title, count }) => <div style={sx(H_SECTION)}><span style={sx("font:500 19px 'Newsreader'")}>{title}</span><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{count}</span></div>;
const More = ({ text }) => <span style={sx('font-size:12.5px;color:var(--muted)')}>{text}</span>;
const ROW = 'display:flex;justify-content:space-between;align-items:center;gap:12px;flex-wrap:wrap;padding:8px 0';
const NoteRef = ({ x }) => <a onClick={x.go} style={sx('display:flex;gap:10px;color:var(--ink);font-size:14px;min-width:0;flex:1')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--ink-3);min-width:34px")}>{x.id}</span><span>{x.title}</span></a>;
const PICK = 'max-width:240px;background:rgba(var(--glass),.6);border:1px dashed rgba(var(--ink-rgb),.25);border-radius:8px;padding:6px 8px;font-size:12.5px;color:var(--ink-4);cursor:pointer';
const SMALL_BTN = "background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:6px 10px;font:500 12px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer";

export function ReviewView({ v }) {
  const { R, L } = v;
  return (
    <main style={sx(`flex:1;min-height:0;overflow:auto;${PAPER}`)}>
      <div style={sx(`padding:${L.pagePad};max-width:800px;margin:0 auto;box-sizing:border-box;display:flex;flex-direction:column;gap:30px;animation:settle .42s cubic-bezier(.22,.8,.24,1) both`)}>
        <div style={sx('display:flex;flex-direction:column;gap:6px')}><span style={sx("font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted)")}>{R.summary}</span><h1 style={sx(`margin:0;font:500 ${L.h1Size}/1.15 'Newsreader'`)}>Review</h1><p style={sx('margin:0;font-size:13.5px;line-height:1.5;color:var(--ink-4);max-width:560px')}>A note's value is in its connections. Tend the box a little each day: give links their reasons, connect islands, make sure everything can be found.</p></div>
        {R.noNotes && <div style={sx("font:italic 400 18px/1.5 'Newsreader';color:var(--ink-4)")}>Nothing to review until you've filed a few notes. <a onClick={R.goInbox} style={sx("font-style:normal;font-family:'Hanken Grotesk';font-size:14px;font-weight:600")}>Process your inbox →</a></div>}
        {R.clean && <div style={sx("padding:18px 20px;border-radius:14px;background:rgba(var(--green-rgb),.08);border:1px solid rgba(var(--green-rgb),.25);font:italic 400 17px/1.45 'Newsreader';color:var(--ink-1)")}>The box is in good shape. Every link has a reason and every note can be found.</div>}

        {R.hasReasons && (
          <section style={sx('display:flex;flex-direction:column;gap:10px')}>
            <Head title="Links without a reason" count={R.reasonCount} />
            {R.reasons.map(x => (
              <div key={x.key} style={sx('display:flex;flex-direction:column;gap:6px;padding:12px 14px;border-radius:12px;background:rgba(var(--glass),.6);border:1px solid rgba(var(--glass),.8)')}>
                <div style={sx('display:flex;gap:8px;align-items:baseline;flex-wrap:wrap;font-size:13px')}><a onClick={x.go} style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--ink-3)")}>{x.from}</a><span style={sx('color:var(--ink-1)')}>{x.fromTitle}</span><span style={sx('color:var(--faint)')}>→</span><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{x.to}</span><span style={sx('color:var(--ink-1)')}>{x.toTitle}</span><span style={sx('margin-left:auto;color:var(--green);font-weight:700')}>{x.mark}</span></div>
                <textarea value={x.val} onChange={x.onChange} placeholder="Why is this connection interesting?" rows={1} style={sx("field-sizing:content;resize:none;background:rgba(var(--paper-rgb-4),.6);border:1px solid rgba(var(--rule-rgb),.8);border-radius:8px;padding:8px 10px;font:italic 400 15px/1.4 'Newsreader';outline:0")} />
              </div>
            ))}
            <More text={R.reasonsMore} />
          </section>
        )}

        {R.hasIslands && (
          <section style={sx('display:flex;flex-direction:column;gap:10px')}>
            <Head title="Islands: no links in or out" count={R.islandCount} />
            {R.islands.map(x => <div key={x.id} style={sx(ROW)}><NoteRef x={x} /><select value="" onChange={x.add} style={sx(PICK)}><option value="">+ Link to…</option>{x.opts.map(o => <option key={o.id} value={o.id}>{o.label}</option>)}</select></div>)}
            <More text={R.islandsMore} />
          </section>
        )}

        {R.hasUnreachable && (
          <section style={sx('display:flex;flex-direction:column;gap:10px')}>
            <Head title="Not reachable from the index" count={R.unreachCount} />
            {R.noIndex && <div style={sx('font-size:13px;color:var(--ink-4)')}>You have no index entries yet. <a onClick={R.goIndex} style={sx('font-weight:600')}>Create one →</a></div>}
            {R.unreachable.map(x => <div key={x.id} style={sx(ROW)}><NoteRef x={x} /><select value="" onChange={x.add} style={sx(PICK)}><option value="">+ Add to entry…</option>{x.opts.map(o => <option key={o.term} value={o.term}>{o.term}</option>)}</select></div>)}
            <More text={R.unreachMore} />
          </section>
        )}

        {R.hasContradictions && (
          <section style={sx('display:flex;flex-direction:column;gap:10px')}>
            <Head title="Open contradictions" count={R.contradictionCount} />
            {R.contradictions.map(x => (
              <div key={x.key} style={sx(ROW)}>
                <div style={sx('display:flex;flex-direction:column;gap:4px;min-width:0')}>
                  <div style={sx('display:flex;gap:8px;align-items:baseline;flex-wrap:wrap;font-size:13px')}><a onClick={x.go} style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--ink-3)")}>{x.from}</a><span style={sx('color:var(--ink-1)')}>{x.fromTitle}</span><span role="img" style={sx('color:var(--accent);align-self:center')} aria-label="contradicts"><Icon n="swap" s={14} w={2} /></span><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{x.to}</span><span style={sx('color:var(--ink-1)')}>{x.toTitle}</span></div>
                  {x.reason && <span style={sx("font:italic 400 14px/1.35 'Newsreader';color:var(--ink-3)")}>{x.reason}</span>}
                </div>
              </div>
            ))}
            <More text={R.contradictionsMore} />
          </section>
        )}

        {R.hasUnchecked && (
          <section style={sx('display:flex;flex-direction:column;gap:10px')}>
            <Head title="Not yet confirmed" count={R.uncheckedCount} />
            {R.unchecked.map(x => (
              <div key={x.id} style={sx(ROW)}><NoteRef x={x} /><div style={sx('display:flex;gap:6px;flex-wrap:wrap')}>
                {x.needOwn && <button onClick={x.markOwn} style={sx(SMALL_BTN)}>It's in my words</button>}
                {x.needOne && <><button onClick={x.markOne} style={sx(SMALL_BTN)}>It's one idea</button><button onClick={x.split} style={sx("background:transparent;border:1px solid rgba(var(--accent-rgb),.3);border-radius:8px;padding:6px 10px;font:500 12px 'Hanken Grotesk';color:var(--accent);cursor:pointer")}>Split it</button></>}
              </div></div>
            ))}
            <More text={R.uncheckedMore} />
          </section>
        )}

        {R.hasResurface && (
          <section style={sx('display:flex;flex-direction:column;gap:10px;padding:18px;border-radius:16px;background:rgba(var(--glass),.5);border:1px solid rgba(var(--glass),.8)')}>
            <div style={sx('display:flex;justify-content:space-between;align-items:baseline;gap:12px;flex-wrap:wrap')}><span style={sx("font:500 19px 'Newsreader'")}>Haven't seen these in a while</span><button className="sb-primary" onClick={R.random} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:7px 12px;font:600 12.5px 'Hanken Grotesk';cursor:pointer;display:flex;align-items:center;gap:6px")}>Random note<Icon n="shuffle" s={14} w={2} /></button></div>
            <span style={sx('font-size:13px;color:var(--ink-4)')}>Re-reading old notes next to new ones is where surprise connections come from.</span>
            {R.resurface.map(x => <a key={x.id} onClick={x.go} style={sx('display:grid;grid-template-columns:40px minmax(0,1fr) auto;gap:10px;align-items:baseline;color:var(--ink);padding:6px 0')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{x.id}</span><span style={sx("font:500 16px/1.3 'Newsreader'")}>{x.title}</span><span style={sx('font-size:12px;color:var(--muted);white-space:nowrap')}>{x.when}</span></a>)}
          </section>
        )}
      </div>
    </main>
  );
}
