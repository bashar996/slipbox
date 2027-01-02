import React from 'react';
import { sx } from '../sx.js';
import { Icon } from './icons.jsx';
import { PAPER, GLASS, LABEL } from './common.js';
import { LiveEditor } from './Editor.jsx';
import { BookIcon, SourceCitation } from './SourceQuote.jsx';

const STEP = 'display:grid;grid-template-columns:34px minmax(0,1fr);gap:14px;padding:16px;border-radius:14px;background:rgba(var(--glass),.55);border:1px solid rgba(var(--glass),.8);cursor:pointer';
const STEP_NUM = "width:28px;height:28px;border-radius:50%;border:1.5px solid var(--ink);display:grid;place-items:center;font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums";

function EmptyBox({ v }) {
  const { N, L } = v;
  return (
    <main style={sx(`flex:1;min-height:0;overflow:auto;${PAPER}`)}>
      <div style={sx(`padding:${L.pagePad};max-width:640px;margin:0 auto;box-sizing:border-box;display:flex;flex-direction:column;gap:26px;animation:settle .42s cubic-bezier(.22,.8,.24,1) both`)}>
        <div style={sx('display:flex;flex-direction:column;gap:10px;padding-top:4vh')}><span style={sx(LABEL)}>Your slip-box is empty</span><h1 style={sx(`margin:0;font:500 ${L.h1Size}/1.15 'Newsreader';text-wrap:pretty`)}>Every slip-box starts with one note. The connections come later, on their own.</h1></div>
        <div style={sx('display:flex;flex-direction:column;gap:12px')}>
          <div onClick={N.capture} className="hv-w85" style={sx(STEP)}><span style={sx(STEP_NUM)}>1</span><span style={sx('display:flex;flex-direction:column;gap:3px')}><span style={sx('font-weight:600;font-size:14.5px')}>Catch a fleeting thought</span><span style={sx('font-size:13px;line-height:1.45;color:var(--ink-4)')}>Anything that occurs to you. Press N anywhere. You'll process it later.</span></span></div>
          <div onClick={N.read} className="hv-w85" style={sx(STEP)}><span style={sx(STEP_NUM)}>2</span><span style={sx('display:flex;flex-direction:column;gap:3px')}><span style={sx('font-weight:600;font-size:14.5px')}>Read with a pen in hand</span><span style={sx('font-size:13px;line-height:1.45;color:var(--ink-4)')}>Add a source, then keep brief literature notes in your own words, with the page.</span></span></div>
          <div onClick={N.start} style={sx('display:grid;grid-template-columns:34px minmax(0,1fr);gap:14px;padding:16px;border-radius:14px;background:var(--accent);color:var(--on-accent);cursor:pointer;box-shadow:0 10px 24px rgba(var(--ink-rgb),.18)')}><span style={sx("width:28px;height:28px;border-radius:50%;border:1.5px solid var(--paper);display:grid;place-items:center;font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums")}>3</span><span style={sx('display:flex;flex-direction:column;gap:3px')}><span style={sx('font-weight:600;font-size:14.5px')}>Write permanent note 1</span><span style={sx('font-size:13px;line-height:1.45;color:rgba(var(--paper-rgb-3),.75)')}>One idea, in full sentences, as if for someone who hasn't read what you read.</span></span></div>
        </div>
        {N.hasInbox && <a onClick={N.process} style={sx('font-size:13.5px;font-weight:600')}>{N.inboxText} — process them →</a>}
        {N.canSample && <div style={sx('border-top:1px solid rgba(var(--ink-rgb),.08);padding-top:16px;font-size:13px;color:var(--ink-4)')}>Just looking? <a onClick={N.sample} style={sx('font-weight:600')}>Explore a sample slip-box →</a></div>}
      </div>
    </main>
  );
}

function Paras({ paras, size }) {
  return paras.map((p, i) => (
    <div key={i} className="sbx-fmt" style={sx(`margin:0;font:400 ${size}/1.62 'Newsreader';text-wrap:pretty;overflow-wrap:anywhere`)}>
      {p.lines.map((ln, k) => (
        <span key={k} className={ln.cls}>
          {ln.task && <span className="box" role="img" aria-label={ln.done ? 'Done' : 'Not done'}>{ln.done ? '✓' : ''}</span>}
          <span>{ln.segs.map((sg, j) => sg.isLink ? <a key={j} onClick={sg.go} title={sg.tip} className={sg.cls} style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums;font-size:.78em;font-weight:600;background:rgba(var(--accent-rgb),.07);padding:1px 5px;border-radius:4px")}>→ {sg.id}</a>
            : sg.isBroken ? <span key={j} title={sg.tip} style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums;font-size:.78em;color:var(--faint);text-decoration:line-through;background:rgba(var(--ink-rgb),.05);padding:1px 5px;border-radius:4px")}>→ {sg.id}</span>
            : <span key={j} className={sg.cls || undefined}>{sg.text}</span>)}</span>
        </span>
      ))}
    </div>
  ));
}

const PANE = 'min-height:0;min-width:0;display:flex;flex-direction:column;background:rgba(var(--paper-rgb),.86);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border:1px solid rgba(var(--glass),.78);box-shadow:inset 0 1px 0 rgba(var(--glass),.9),0 16px 44px rgba(var(--shadow-rgb),.09);border-radius:20px';
const BTN = "border-radius:10px;padding:9px 14px;min-height:36px;font:600 12.5px 'Hanken Grotesk';cursor:pointer";

// The note beside this one (D4). Read-only; Open makes it the main note.
function BesidePane({ v }) {
  const { N, L } = v, B = N.beside;
  return (
    <section aria-label={`Beside: ${B.id} ${B.title}`} style={sx(`${PANE};overflow:hidden`)}>
      <div style={sx(`display:flex;justify-content:space-between;align-items:center;gap:8px;padding:12px 16px 12px ${B.contra ? '70px' : '22px'};border-bottom:1px solid rgba(var(--ink-rgb),.07);font-size:12.5px;color:var(--muted)`)}>
        <span>Beside <span style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums")}>{N.id}</span></span>
        <div style={sx('display:flex;gap:6px')}>
          <button onClick={B.swap} title="Make this the main note" style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:5px 10px;font:500 12px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>Open</button>
          <button onClick={B.close} aria-label="Close split" title="Close split (esc)" style={sx('width:30px;height:30px;background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;color:var(--ink-4);display:grid;place-items:center;cursor:pointer')}><Icon n="close" s={14} w={2} /></button>
        </div>
      </div>
      <div style={sx('flex:1;min-height:0;overflow:auto;padding:26px 28px;display:flex;flex-direction:column;gap:16px')}>
        <div style={sx("font:600 14px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{B.id}</div>
        <h2 style={sx("margin:0;font:500 28px/1.18 'Newsreader';letter-spacing:-.01em;text-wrap:pretty")}>{B.title}</h2>
        <Paras paras={B.paras} size={L.bodySize} />
      </div>
      {B.contra && !B.resolving && <div style={sx('display:flex;gap:8px;flex-wrap:wrap;padding:14px 16px;border-top:1px solid rgba(var(--ink-rgb),.07)')}>
        {B.open && <button className="sb-primary" onClick={B.startResolve} style={sx(`${BTN};background:var(--accent);color:var(--on-accent);border:0`)}>Resolve with a new note</button>}
        {B.open && <button onClick={B.stillOpen} style={sx(`${BTN};background:transparent;border:1px solid rgba(var(--ink-rgb),.16);color:var(--ink-3)`)}>Still open</button>}
        {B.resolved && <span style={sx('align-self:center;font-size:12.5px;color:var(--green)')}>Resolved: another note links to both.</span>}
        <button onClick={B.close} style={sx(`${BTN};background:transparent;border:1px solid rgba(var(--ink-rgb),.16);color:var(--ink-3);margin-left:auto`)}>Close split</button>
      </div>}
      {B.resolving && <div role="group" aria-label="Resolve the contradiction" style={sx('display:flex;flex-direction:column;gap:10px;padding:14px 16px;border-top:1px solid rgba(var(--ink-rgb),.07);background:rgba(var(--paper-rgb),.6)')}>
        <span style={sx(LABEL)}>What resolves it?</span>
        <textarea autoFocus value={B.resolution} onChange={B.onResolution} onKeyDown={B.onResolveKey} rows={2} aria-label="What resolves it?" placeholder="State it as a claim" style={sx("resize:vertical;background:var(--surface);border:1px solid var(--edge);border-radius:10px;padding:10px 12px;font:500 16px/1.35 'Newsreader';color:var(--ink)")} />
        <div style={sx('display:flex;gap:8px;align-items:center;flex-wrap:wrap')}>
          <span style={sx('flex:1;min-width:160px;font-size:12px;color:var(--muted)')}>It becomes {B.newId}, after {N.id}, linked to both.</span>
          <button onClick={B.cancelResolve} style={sx(`${BTN};background:transparent;border:1px solid rgba(var(--ink-rgb),.16);color:var(--ink-3)`)}>Cancel</button>
          <button className="sb-primary" onClick={B.file} disabled={!B.canFile} style={sx(`${BTN};background:var(--accent);color:var(--on-accent);border:0;opacity:${B.canFile ? 1 : .35}`)}>File as {B.newId}</button>
        </div>
      </div>}
    </section>
  );
}

function Divider({ B }) {
  return (
    <div role="separator" aria-orientation="vertical" aria-label="Resize split" aria-valuemin={25} aria-valuemax={75} aria-valuenow={Math.round(B.w * 100)} tabIndex={0} onPointerDown={B.onDivider} onKeyDown={B.onDividerKey} className="split-div" title="Drag to resize. Arrow keys work too.">
      {B.contra && <span className={'faceoff-pill' + (B.resolved ? ' done' : '')} aria-label={`${B.typeLabel}${B.resolved ? ', resolved' : ''}`}>⇄ {B.typeLabel}</span>}
    </div>
  );
}

function Article({ v }) {
  const { N, L } = v;
  return (
    <article style={sx(`padding:${L.articlePad};display:flex;flex-direction:column;gap:18px;width:100%;max-width:${L.articleMax};margin:0 auto;box-sizing:border-box;animation:settle .42s cubic-bezier(.22,.8,.24,1) both`)}>
      {N.hasPrompt && <div style={sx("font:italic 400 15px/1.4 'Newsreader';color:var(--ink-4);border-left:2px solid var(--accent);padding-left:12px")}>Answering: {N.prompt}</div>}
      <div style={sx("font:600 14px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{N.id}</div>
      {N.editing && <>
        <textarea ref={N.titleRef} value={N.title} onChange={N.onTitle} placeholder="State the idea as a claim" rows={1} style={sx(`field-sizing:content;resize:none;border:0;outline:0;background:transparent;padding:0;margin:0;font:500 ${L.titleSize}/1.15 'Newsreader';letter-spacing:-.01em`)} />
        <LiveEditor key={N.id} value={N.body} onChange={N.setBody} suggest={N.suggest} onNewNote={N.newLinked} api={N.edApi} onFocusChange={N.edFocus} label={`Text of note ${N.id}`} placeholder="Explain it in your own words, as if to someone who hasn't read the source. Type [[ to link a note." style={sx(`padding:2px 0;font:400 ${L.bodySize}/1.6 'Newsreader'`)} />
        <div style={sx('font-size:12px;color:var(--muted);margin-top:-8px')}>**bold** · _italic_ · ==highlight== · - list · &gt; quote · [[ links a note · Format menu for more</div>
        <div style={sx('display:flex;gap:10px;align-items:center;flex-wrap:wrap;font-size:13px;color:var(--muted)')}>
          <BookIcon />
          <select value={N.source} onChange={N.onSource} style={sx('background:rgba(var(--glass),.7);border:1px solid var(--edge);border-radius:6px;padding:6px 8px;font-size:13px;max-width:min(320px,100%);min-width:0')}><option value="">No source: my own thinking</option>{v.sourceOpts.map(o => <option key={o.id} value={o.id}>{o.label}</option>)}</select>
          <input value={N.page} onChange={N.onPage} placeholder="p." style={sx('width:56px;background:rgba(var(--glass),.7);border:1px solid var(--edge);border-radius:6px;padding:6px 8px;font-size:13px')} />
        </div>
      </>}
      {N.reading && <>
        <h1 onClick={N.startEdit} style={sx(`margin:0;font:500 ${L.titleSize}/1.15 'Newsreader';letter-spacing:-.01em;text-wrap:pretty;cursor:text;overflow-wrap:anywhere`)}>{N.titleShown}</h1>
        <div onClick={N.startEdit} style={sx('display:flex;flex-direction:column;gap:14px;cursor:text')}>
          <Paras paras={N.paras} size={L.bodySize} />
          {N.noBody && <p style={sx("margin:0;font:italic 400 17px/1.5 'Newsreader';color:var(--faint)")}>No explanation yet. Click to write one.</p>}
        </div>
        {N.hasSource && <div style={sx('padding-top:2px')}><SourceCitation source={{ author: N.srcAuthor, title: N.srcTitle, year: N.srcYear }} page={N.srcPage} /></div>}
      </>}
      {N.beside && N.beside.hasReason && <div style={sx(`border:1.5px dashed rgba(var(--accent-rgb),.45);border-radius:12px;padding:10px 14px;display:flex;flex-direction:column;gap:3px`)}><span style={sx("font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--accent)")}>Why you linked them</span><span style={sx("font:italic 400 16px/1.4 'Newsreader';color:var(--ink-3)")}>{N.beside.reason}</span></div>}
      {N.showChecks && (
        <div style={sx('margin-top:14px;border-radius:14px;background:rgba(var(--paper-rgb-5),.72);border:1px solid rgba(var(--rule-rgb),.85);box-shadow:inset 0 1px 0 rgba(var(--glass),.7);padding:16px 18px;display:flex;flex-direction:column;gap:12px')}>
          <div style={sx('display:flex;justify-content:space-between;align-items:baseline;gap:10px')}><span style={sx("font:600 13px 'Hanken Grotesk'")}>{N.checkTitle}</span><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--ink-4)")}>{N.doneText}</span></div>
          <div style={sx('display:grid;grid-template-columns:repeat(auto-fit,minmax(230px,1fr));gap:10px 24px;font-size:13.5px')}>
            {N.checks.map((ck, i) => (
              <div key={i} onClick={ck.onClick} style={sx(`display:flex;gap:10px;align-items:flex-start;cursor:${ck.cursor}`)}>
                <span style={sx(`flex:none;width:17px;height:17px;margin-top:1px;border-radius:5px;box-sizing:border-box;display:grid;place-items:center;font-size:11px;background:${ck.boxBg};color:var(--paper);border:1.5px solid ${ck.boxBorder};transition:background .15s`)}>{ck.mark}</span>
                <span style={sx('display:flex;flex-direction:column;gap:2px')}><span>{ck.label}</span>{ck.hasSub && <span style={sx(`font-size:12px;color:${ck.subColor}`)}>{ck.sub}{ck.hasAction && <> · <a onClick={ck.onAction} style={sx('font-weight:600')}>{ck.actionLabel}</a></>}</span>}</span>
              </div>
            ))}
          </div>
          {N.showPrompt && (
            <div style={sx('border-top:1px solid rgba(var(--ink-rgb),.08);padding-top:12px;display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap')}>
              <span style={sx("font:italic 400 16px/1.4 'Newsreader';color:var(--ink-3);flex:1;min-width:200px")}>{N.prompt2}</span>
              <div style={sx('display:flex;gap:8px;flex-wrap:wrap')}><button onClick={N.nextPrompt} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.18);border-radius:8px;padding:7px 10px;min-height:34px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-4);cursor:pointer")}>Another question</button><button className="sb-primary" onClick={N.answer} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:7px 12px;min-height:34px;font:600 12.5px 'Hanken Grotesk';cursor:pointer")}>Answer as <span style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums")}>{N.continueId}</span></button></div>
            </div>
          )}
        </div>
      )}
    </article>
  );
}

function MapPanel({ N }) {
  const M = N.map;
  return (
    <section aria-label={`Map around ${N.id}`} style={sx('display:flex;flex-direction:column;gap:10px')}>
      <div style={sx('display:flex;justify-content:space-between;align-items:center')}><span style={sx(LABEL)}>Around {N.id}</span>
        <div role="radiogroup" aria-label="Map depth" style={sx('display:flex;gap:2px;padding:2px;border-radius:8px;background:rgba(var(--ink-rgb),.06)')}>{M.depths.map(d => <button key={d.key} role="radio" aria-checked={d.on} onClick={d.pick} style={sx(`border:0;border-radius:6px;padding:3px 8px;font:${d.on ? 600 : 500} 11.5px 'Hanken Grotesk';cursor:pointer;background:${d.on ? 'rgba(var(--paper-rgb),.95)' : 'transparent'};color:${d.on ? 'var(--ink)' : 'var(--ink-4)'}`)}>{d.label}</button>)}</div>
      </div>
      <div style={sx('position:relative;aspect-ratio:1/1;border-radius:14px;border:1px solid rgba(var(--rule-rgb),.85);background-color:rgba(var(--paper-rgb),.5);background-image:radial-gradient(rgba(var(--ink-rgb),.09) 1px,transparent 1px);background-size:18px 18px')}>
        <div style={sx('position:absolute;inset:9%')}>
          <svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true" style={sx('position:absolute;inset:0;width:100%;height:100%;overflow:visible')}>
            {M.edges.map(e => <line key={e.key} x1={e.x1} y1={e.y1} x2={e.x2} y2={e.y2} style={{ stroke: e.color }} strokeOpacity={e.opacity} strokeWidth={e.width} strokeDasharray={e.dash || 'none'} strokeLinecap="round" vectorEffect="non-scaling-stroke" />)}
          </svg>
          {M.nodes.map(d => <button key={d.id} className="map-dot" onClick={d.go} onContextMenu={d.menu} aria-label={`${d.id}, ${d.title}`} title={`${d.id} · ${d.title}`} style={sx(`left:${d.x}%;top:${d.y}%`)}><span className="dot" data-center={d.center ? '1' : undefined} /><span className="id">{d.id}</span></button>)}
        </div>
        {M.lonely && <div style={sx("position:absolute;left:12%;right:12%;bottom:12%;text-align:center;font:italic 400 14px/1.4 'Newsreader';color:var(--ink-4)")}>No connections yet. Link it to something, or continue the thought.</div>}
      </div>
      {M.legend.length > 0 && <div aria-label="Legend" style={sx('display:flex;gap:6px 14px;flex-wrap:wrap;font-size:12px;color:var(--ink-3)')}>{M.legend.map(l => <span key={l.key} style={sx('display:flex;align-items:center;gap:6px')}><span aria-hidden="true" style={sx(`width:18px;border-top:2px ${l.line} ${l.color}`)} />{l.label}</span>)}</div>}
      <span style={sx('font-size:12px;color:var(--muted)')}>Click a dot to open it. Right-click for more.</span>
    </section>
  );
}

function SuggestedPanel({ N }) {
  return (
    <section aria-label="Suggested links" style={sx('display:flex;flex-direction:column;gap:12px')}>
      <span style={sx('font-size:12.5px;line-height:1.45;color:var(--ink-4)')}>Only you link. These notes share words with {N.id}; nothing is linked until you say why.</span>
      {N.noSuggested && <span style={sx("font:italic 400 14px/1.4 'Newsreader';color:var(--ink-4);padding:8px 0")}>Nothing else shares enough words with this note yet.</span>}
      {N.suggested.map(x => (
        <div key={x.id} data-suggest={x.id} style={sx('border:1px dashed rgba(var(--ink-rgb),.2);background:rgba(var(--glass),.5);border-radius:12px;padding:12px;display:flex;flex-direction:column;gap:8px')}>
          <div style={sx('display:flex;gap:8px;align-items:baseline')}>
            <a onClick={x.go} style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent);flex:none")}>{x.id}</a>
            <a onClick={x.go} style={sx('font-weight:600;color:var(--ink);flex:1;min-width:0')}>{x.title}</a>
            <span role="img" aria-label={`Match strength ${x.strength} of 3`} style={sx('display:flex;align-items:flex-end;gap:2px;flex:none;align-self:center')}>{x.bars.map(b => <span key={b.key} style={sx(`width:4px;height:${b.h}px;border-radius:1px;background:${b.on ? 'var(--accent)' : 'rgba(var(--ink-rgb),.18)'}`)} />)}</span>
          </div>
          <span style={sx('font-size:12.5px;color:var(--ink-4)')}>Both mention {x.shared.map((w, i) => <React.Fragment key={w}>{i ? ', ' : ''}<i style={sx('color:var(--accent)')}>{w}</i></React.Fragment>)}</span>
          <div style={sx('display:flex;gap:8px')}>
            <button className="sb-primary" onClick={x.link} aria-label={`Link ${N.id} to ${x.id}…`} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:6px 12px;min-height:30px;font:600 12.5px 'Hanken Grotesk';cursor:pointer")}>Link…</button>
            <button onClick={x.dismiss} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:6px 12px;min-height:30px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>Not related</button>
          </div>
        </div>
      ))}
      {N.linked.length > 0 && <div style={sx('display:flex;flex-direction:column;gap:6px;padding-top:6px')}><span style={sx(LABEL)}>Linked · {N.linked.length}</span><div style={sx('display:flex;gap:6px;flex-wrap:wrap')}>{N.linked.map(l => <button key={l.id} onClick={l.go} aria-label={`${l.id}, ${l.title}`} title={l.title} style={sx("border:1px solid rgba(var(--ink-rgb),.14);background:rgba(var(--glass),.45);border-radius:14px;padding:3px 10px;font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--ink-3);cursor:pointer")}>{l.id}</button>)}</div></div>}
    </section>
  );
}

function Context({ v }) {
  const { N, L } = v;
  const sel = "background:transparent;border:1px dashed rgba(var(--ink-rgb),.25);font-size:12px;color:var(--ink-4);cursor:pointer";
  return (
    <aside aria-label="Links and context" onDragOver={N.onDragOver} onDragLeave={N.onDragLeave} onDrop={N.onDrop} style={sx(`min-height:0;overflow:${L.panelOverflow};padding:20px 18px;display:flex;flex-direction:column;gap:22px;font-size:13px;${GLASS}${N.dragOver ? ';box-shadow:inset 0 0 0 2px rgba(var(--accent-rgb),.5)' : ''}`)}>
      <div role="radiogroup" aria-label="Side panel" onKeyDown={N.sideKey} style={sx('display:flex;gap:2px;padding:3px;border-radius:10px;background:rgba(var(--ink-rgb),.06);flex:none')}>
        {N.sideTabs.map(t => <button key={t.key} data-side={t.key} role="radio" aria-checked={t.on} tabIndex={t.on ? 0 : -1} onClick={t.pick} style={sx(`flex:1;border:0;border-radius:8px;padding:5px 8px;min-height:28px;font:${t.on ? 600 : 500} 12.5px 'Hanken Grotesk';cursor:pointer;white-space:nowrap;background:${t.on ? 'rgba(var(--paper-rgb),.95)' : 'transparent'};color:${t.on ? 'var(--ink)' : 'var(--ink-4)'};box-shadow:${t.on ? '0 1px 3px rgba(var(--shadow-rgb),.12)' : 'none'}`)}>{t.label}</button>)}
      </div>
      {N.side === 'links' && <>
      <section style={sx('display:flex;flex-direction:column;gap:8px')}>
        <div style={sx('display:flex;justify-content:space-between;align-items:baseline')}><span style={sx(LABEL)}>In the sequence</span><a onClick={N.inGraph} style={sx('font-size:12px;color:var(--ink-3)')}>See in graph</a></div>
        {N.seq.map(q => <div key={q.arrow + q.id} onClick={q.go} className="hv-w55" style={sx('display:grid;grid-template-columns:52px 1fr;gap:8px;align-items:baseline;padding:4px 6px;margin:0 -6px;border-radius:6px;cursor:pointer')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted);display:flex;align-items:center;gap:6px")}><Icon n={q.arrow} s={12} w={2.2} />{q.id}</span><span>{q.title}</span></div>)}
        <button onClick={N.continueNote} className="sb-primary" style={sx("margin-top:4px;display:flex;align-items:center;justify-content:center;gap:7px;background:var(--accent);border:0;color:var(--on-accent);border-radius:10px;padding:8px 12px;min-height:38px;font:600 13px 'Hanken Grotesk';cursor:pointer")}><Icon n="plus" s={15} w={2.4} /><span>Continue the thought as <span style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums")}>{N.continueId}</span></span></button>
      </section>
      <section style={sx('display:flex;flex-direction:column;gap:10px')}>
        <div style={sx(LABEL)}>Links out · {N.linkCount}</div>
        {N.links.map(l => (
          <div key={l.id} data-link={l.id} style={sx(`background:var(--surface);border:1px solid ${l.border};border-left:3px solid ${l.edge};border-radius:10px;padding:10px 12px;display:flex;flex-direction:column;gap:4px`)}>
            <div style={sx('display:flex;gap:6px;align-items:center')}><a onClick={l.go} style={sx(`font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;flex:1;color:${l.idColor}`)}>{l.id}</a>{l.live && <select className="lt-chip" value={l.type} onChange={l.setType} aria-label={`Link type for ${l.id}: ${l.typeLabel}`} title="Link type (optional)" style={sx(`color:${l.typeColor};font-weight:${l.type ? 600 : 500}`)}><option value="">{l.type ? 'No type' : 'Type…'}</option><option value="supports">Supports</option><option value="contradicts">Contradicts</option><option value="extends">Extends</option><option value="example">Example</option></select>}{l.live && <button onClick={l.beside} title="Open beside this note" aria-label={`Open ${l.id} beside this note`} style={sx('background:transparent;border:0;color:var(--ink-4);cursor:pointer;padding:0 2px;font-size:13px')}>⇆</button>}<button onClick={l.remove} title="Remove link" aria-label="Remove link" style={sx('background:transparent;border:0;color:var(--faint);cursor:pointer;padding:0 2px;font-size:15px')}>×</button></div>
            <a onClick={l.go} style={sx(`font-weight:600;color:var(--ink);text-decoration:${l.titleDeco}`)}>{l.title}</a>
            {l.live && <textarea value={l.reason} onChange={l.setReason} placeholder="Why is this link interesting?" rows={1} style={sx("field-sizing:content;resize:none;border:0;outline:0;background:transparent;padding:0;font:italic 400 14px/1.35 'Newsreader';color:var(--ink-3)")} />}
            {l.gone && <span style={sx('font-size:12px;color:var(--muted)')}>The note this pointed to was deleted.</span>}
          </div>
        ))}
        <div aria-hidden="true" style={sx(`padding:14px;border-radius:12px;border:1.5px dashed rgba(var(--accent-rgb),${N.dragOver ? '.9' : '.5'});background:rgba(var(--accent-rgb),${N.dragOver ? '.12' : '.05'});text-align:center;font-size:13px;color:var(--accent);transition:background .15s`)}>{N.dragOver ? 'Drop to link it' : 'Drop a note here to link it'}</div>
        <select value="" onChange={N.addLink} aria-label="Link to another note" style={sx('background:rgba(var(--glass),.45);border:1px dashed rgba(var(--ink-rgb),.25);border-radius:8px;padding:8px 9px;font-size:12.5px;color:var(--ink-4);cursor:pointer;min-width:0')}><option value="">+ Link to another note…</option>{N.linkOpts.map(o => <option key={o.id} value={o.id}>{o.label}</option>)}</select>
      </section>
      <section style={sx('display:flex;flex-direction:column;gap:8px')}>
        <div style={sx(LABEL)}>Backlinks · {N.backCount}</div>
        {N.backs.map(b => <div key={b.id} onClick={b.go} className="hv-w55" style={sx('display:flex;flex-direction:column;gap:2px;padding:4px 6px;margin:0 -6px;border-radius:6px;cursor:pointer')}><div style={sx('display:flex;gap:8px')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{b.id}</span><span>{b.title}</span></div>{b.hasReason && <span style={sx("font:italic 400 13px/1.35 'Newsreader';color:var(--ink-4);padding-left:2px")}>{b.reason}</span>}</div>)}
        {N.noBacks && <span style={sx('color:var(--muted)')}>Nothing points here yet.</span>}
      </section>
      <section style={sx('display:flex;flex-direction:column;gap:8px')}>
        <div style={sx(LABEL)}>Index entries</div>
        <div style={sx('display:flex;gap:6px;flex-wrap:wrap')}>
          {N.entries.map(e => <span key={e.term} onClick={e.go} style={sx('border:1px solid rgba(var(--ink-rgb),.14);background:rgba(var(--glass),.45);border-radius:14px;padding:3px 10px;cursor:pointer')}>{e.term}</span>)}
          {N.noIndex && <a onClick={N.goIndex} style={sx('font-size:12.5px')}>Create your first index entry →</a>}
          <select value="" onChange={N.addEntry} style={sx(`${sel};border-radius:14px;padding:3px 8px`)}><option value="">+ Add</option>{N.entryOpts.map(o => <option key={o.term} value={o.term}>{o.term}</option>)}</select>
        </div>
      </section>
      <section style={sx('display:flex;flex-direction:column;gap:8px')}>
        <div style={sx(LABEL)}>Used in</div>
        {N.used.map((u, i) => <div key={i} onClick={u.go} style={sx('cursor:pointer')}>{u.kind}: <i style={sx("font-family:'Newsreader';font-size:14px")}>{u.title}</i></div>)}
        <select value="" onChange={N.addProj} style={sx(`align-self:flex-start;${sel};border-radius:8px;padding:5px 8px;max-width:100%`)}><option value="">+ Add to a project…</option>{N.projOpts.map(o => <option key={o.id} value={o.id}>{o.title}</option>)}</select>
      </section>
      </>}
      {N.side === 'map' && <MapPanel N={N} />}
      {N.side === 'suggested' && <SuggestedPanel N={N} />}
      <section style={sx('display:flex;gap:8px;flex-wrap:wrap;border-top:1px solid rgba(var(--ink-rgb),.08);padding-top:14px;margin-top:auto')}>
        <button onClick={N.split} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:6px 10px;font:500 12px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>Split note</button>
        <button onClick={N.del} style={sx("background:transparent;border:1px solid rgba(var(--accent-rgb),.3);border-radius:8px;padding:6px 10px;font:500 12px 'Hanken Grotesk';color:var(--accent);cursor:pointer")}>Delete</button>
      </section>
    </aside>
  );
}

export function NoteView({ v }) {
  const { N, L } = v;
  if (N.empty) return <EmptyBox v={v} />;
  return (
    <div style={sx(`flex:1;min-height:0;display:grid;grid-template-columns:${N.beside ? 'minmax(0,1fr) ' + (N.notFocus ? '300px' : '') : L.noteCols};gap:14px;overflow:${L.scrollOuter};align-content:start;grid-auto-rows:${L.rows}`)}>
      {N.beside ? <div style={sx(`min-height:0;min-width:0;display:grid;grid-template-columns:${N.beside.cols};gap:0`)}>
        <NoteMain v={Object.assign({}, v, { L: Object.assign({}, L, { titleSize: '28px', articlePad: '28px 30px 32px', hideOnMobile: 'none' }) })} />
        <Divider B={N.beside} />
        <BesidePane v={v} />
      </div> : <NoteMain v={v} />}
      {N.notFocus && <Context v={v} />}
    </div>
  );
}

function NoteMain({ v }) {
  const { N, L } = v;
  return (
      <main style={sx(`min-height:0;min-width:0;overflow:${L.panelOverflow};display:flex;flex-direction:column;background:rgba(var(--paper-rgb),.86);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border:1px solid rgba(var(--glass),.78);box-shadow:inset 0 1px 0 rgba(var(--glass),.9),0 16px 44px rgba(var(--shadow-rgb),.09);border-radius:20px;transition:box-shadow .3s`)}>
        <div style={sx(`display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap;padding:${L.headerPad};border-bottom:1px solid rgba(var(--ink-rgb),.07);font-size:12.5px;color:var(--muted);position:sticky;top:0;background:rgba(var(--paper-rgb),.74);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);z-index:2;border-radius:20px 20px 0 0`)}>
          <div style={sx('display:flex;gap:7px;align-items:center;flex-wrap:wrap;min-width:0')}><span>Slip-box</span>{N.crumbs.map(c => <span key={c.id} style={sx('display:flex;gap:7px')}><span>/</span><a onClick={c.go} style={sx('color:var(--ink-4)')}><span style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums;font-size:11.5px")}>{c.id}</span> <span style={sx(`display:${L.hideOnMobile}`)}>{c.short}</span></a></span>)}</div>
          <div style={sx('display:flex;gap:8px;align-items:center')}>
            {N.showPill && <span style={sx("font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;padding:4px 8px;border-radius:12px;background:rgba(var(--ink-rgb),.06);color:var(--ink-3)")} title="Before-you-file checklist">{N.doneText}</span>}
            <span style={sx(`display:${L.hideOnMobile};font:600 10px 'Hanken Grotesk';letter-spacing:.07em;text-transform:uppercase;border:1px solid var(--ink);color:var(--ink);padding:3px 7px;border-radius:4px`)}>Permanent</span>
            <span style={sx(`display:${L.hideOnMobile}`)}>{N.ago}</span>
            {N.layout.length > 0 && <div role="radiogroup" aria-label="Layout" style={sx('display:flex;gap:2px;padding:2px;border-radius:8px;background:rgba(var(--ink-rgb),.06)')}>{N.layout.map(o => <button key={o.key} role="radio" aria-checked={o.on} disabled={!o.enabled} onClick={o.pick} title={o.key === 'split' ? 'Open a linked note beside this one' : 'One note'} style={sx(`border:0;border-radius:6px;padding:4px 9px;min-height:26px;font:${o.on ? 600 : 500} 12px 'Hanken Grotesk';cursor:${o.enabled ? 'pointer' : 'default'};opacity:${o.enabled ? 1 : .4};background:${o.on ? 'rgba(var(--paper-rgb),.95)' : 'transparent'};color:${o.on ? 'var(--ink)' : 'var(--ink-4)'};box-shadow:${o.on ? '0 1px 3px rgba(var(--shadow-rgb),.12)' : 'none'}`)}>{o.label}</button>)}</div>}
            <button onClick={N.toggleFocus} title="Focus mode (F)" className="hv-ink" style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.18);border-radius:8px;padding:6px 10px;min-height:32px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>{N.focusLabel}</button>
            <button onClick={N.toggleEdit} style={sx(`background:${N.editBg};color:${N.editColor};border:1px solid var(--ink);border-radius:8px;padding:6px 12px;min-height:32px;font:600 12.5px 'Hanken Grotesk';cursor:pointer`)}>{N.editLabel}</button>
          </div>
        </div>
        <Article v={v} />
      </main>
  );
}
