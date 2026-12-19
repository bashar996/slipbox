import React from 'react';
import { sx } from '../sx.js';
import { PAPER } from './common.js';

const Intro = ({ L, title, children, max = 560 }) => <div style={sx('display:flex;flex-direction:column;gap:6px')}><h1 style={sx(`margin:0;font:500 ${L.h1Size}/1.15 'Newsreader'`)}>{title}</h1><p style={sx(`margin:0;font-size:13.5px;line-height:1.5;color:var(--ink-4);max-width:${max}px`)}>{children}</p></div>;
const Page = ({ L, max, gap, children, mainRef }) => (
  <main ref={mainRef} style={sx(`flex:1;min-height:0;overflow:auto;${PAPER}`)}>
    <div style={sx(`padding:${L.pagePad};max-width:${max}px;margin:0 auto;box-sizing:border-box;display:flex;flex-direction:column;gap:${gap}px;animation:settle .42s cubic-bezier(.22,.8,.24,1) both`)}>{children}</div>
  </main>
);
const INPUT = 'background:var(--surface);border:1px solid var(--rule);border-radius:8px;padding:9px 10px;font-size:14px;outline:0';
const X_BTN = 'background:transparent;border:0;color:var(--faint);cursor:pointer;font-size:15px';

export function LitView({ v }) {
  const { LT, L } = v;
  return (
    <Page L={L} max={820} gap={28} mainRef={LT.ref}>
      <Intro L={L} title="Literature notes">Short, selective, in your own words, with the page. They stay with their source. The thinking happens when you develop them into permanent notes.</Intro>
      {LT.noSources && <div style={sx('padding:16px 18px;border-radius:14px;background:rgba(var(--blue-bg-rgb),.4);border:1px solid rgba(var(--blue-rgb),.15);font-size:13.5px;color:var(--blue)')}>Literature notes belong to a source. <a onClick={LT.goSources} style={sx('font-weight:600')}>Add what you're reading first →</a></div>}
      {LT.hasSources && (
        <div style={sx('display:flex;flex-direction:column;gap:10px;padding:16px;border-radius:16px;background:rgba(var(--blue-bg-rgb),.32);border:1px solid rgba(var(--blue-rgb),.14)')}>
          <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap')}><span style={sx("font:600 13px 'Hanken Grotesk';color:var(--blue)")}>While reading</span><select value={LT.src} onChange={LT.onSrc} style={sx('max-width:100%;min-width:0;background:var(--surface);border:1px solid var(--edge);border-radius:8px;padding:7px 9px;font-size:13px')}><option value="">Choose a source…</option>{v.sourceOpts.map(o => <option key={o.id} value={o.id}>{o.label}</option>)}</select></div>
          <textarea value={LT.text} onChange={LT.onText} placeholder="What does the author say, in your words? Two or three sentences." style={sx("field-sizing:content;min-height:72px;resize:none;background:var(--surface);border:1px solid var(--edge);border-radius:10px;padding:10px 12px;font:400 16px/1.5 'Newsreader';outline:0")} />
          <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;flex-wrap:wrap')}>
            <div style={sx('display:flex;gap:10px;align-items:center')}><input value={LT.page} onChange={LT.onPage} placeholder="Page" style={sx('width:72px;background:var(--surface);border:1px solid var(--edge);border-radius:8px;padding:7px 9px;font-size:13px;outline:0')} /><span style={sx(`font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:${LT.countColor}`)}>{LT.count}</span></div>
            <button className="sb-primary" onClick={LT.save} disabled={LT.disabled} style={sx(`background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:8px 14px;min-height:38px;font:600 13px 'Hanken Grotesk';cursor:pointer;opacity:${LT.opacity}`)}>Save literature note</button>
          </div>
          {LT.hasWarn && <span style={sx(`font-size:12.5px;color:${LT.warnColor}`)}>{LT.warn}</span>}
        </div>
      )}
      {v.litGroups.map(g => (
        <section key={g.key} style={sx('display:flex;flex-direction:column;gap:8px')}>
          <div style={sx('display:flex;justify-content:space-between;align-items:baseline;gap:12px;flex-wrap:wrap;border-bottom:1px solid rgba(var(--ink-rgb),.08);padding-bottom:8px')}><div style={sx('display:flex;flex-direction:column;gap:2px;min-width:0')}><span style={sx("font:italic 500 19px/1.25 'Newsreader'")}>{g.title}</span><span style={sx('font-size:12.5px;color:var(--ink-4)')}>{g.author} · {g.year}</span></div><button onClick={g.add} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:5px 10px;font:500 12px 'Hanken Grotesk';color:var(--ink-4);cursor:pointer")}>+ Note</button></div>
          {g.notes.map(l => <div key={l.id} style={sx('display:grid;grid-template-columns:48px minmax(0,1fr) auto;gap:12px;align-items:baseline;padding:6px 0')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--blue)")}>{l.id}</span><span style={sx("font:400 16px/1.5 'Newsreader'")}>{l.text} <span style={sx("font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{l.pageText}</span></span><a onClick={l.develop} style={sx('font-size:12.5px;font-weight:600;white-space:nowrap')}>Develop →</a></div>)}
        </section>
      ))}
      {LT.empty && <div style={sx("font:italic 400 17px/1.5 'Newsreader';color:var(--ink-4)")}>No literature notes yet.</div>}
      {LT.hasOrphans && <div style={sx('font-size:12.5px;color:var(--muted)')}>{LT.orphanText}</div>}
    </Page>
  );
}

export function SourcesView({ v }) {
  const { L, srcDraft: sd } = v;
  return (
    <Page L={L} max={920} gap={22}>
      <Intro L={L} title="Sources" max={9999}>Your reference manager. Every literature note and permanent note can point back here.</Intro>
      <div style={sx('display:flex;flex-direction:column')}>
        {L.srcHead && <div style={sx(`display:grid;grid-template-columns:${L.srcCols};gap:12px;padding:0 0 8px;font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted);border-bottom:1px solid rgba(var(--ink-rgb),.1)`)}><span>Title</span><span>Author</span><span>Year</span><span>Lit.</span><span>Cited</span><span /></div>}
        {v.srcRows.map(r => (
          <React.Fragment key={r.key}>
          <div onClick={r.go} className="hv-w50" style={sx(`display:grid;grid-template-columns:${L.srcCols};gap:12px;padding:11px 0;align-items:baseline;border-bottom:1px solid rgba(var(--ink-rgb),.06);cursor:pointer`)}>
            <span style={sx('display:flex;flex-direction:column;gap:2px;min-width:0')}><i style={sx("font:italic 400 16px/1.3 'Newsreader'")}>{r.title}</i><span style={sx('font-size:11.5px;color:var(--muted)')}>{r.kind}</span>{L.srcMeta && <span style={sx('font-size:12px;color:var(--ink-4)')}>{r.meta}</span>}
              <span style={sx('display:flex;gap:10px;align-items:baseline;flex-wrap:wrap;font-size:12px')}>
                {r.url && <a href={r.url} target="_blank" rel="noreferrer" onClick={r.stop} title={r.url} style={sx('color:var(--blue);text-decoration:none;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;max-width:100%')}>{r.linkLabel} ↗</a>}
                {!r.link && <button onClick={r.editLink} className="src-link-btn" style={sx('background:transparent;border:0;padding:0;color:var(--muted);font-size:12px;cursor:pointer')}>{r.url ? 'Edit link' : '+ Link'}</button>}
              </span></span>
            {L.srcHead && <><span style={sx('font-size:13.5px')}>{r.author}</span><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums")}>{r.year}</span><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--blue)")}>{r.litCount}</span><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums")}>{r.citeCount}</span></>}
            <button onClick={r.remove} title="Remove source" aria-label="Remove source" style={sx(`${X_BTN};padding:0`)}>×</button>
          </div>
          {r.link && (
            <div style={sx('display:flex;flex-direction:column;gap:6px;padding:8px 0 12px;border-bottom:1px solid rgba(var(--ink-rgb),.06)')}>
              <div style={sx('display:flex;gap:8px;flex-wrap:wrap;align-items:center')}>
                <input autoFocus value={r.link.val} onChange={r.link.onVal} onKeyDown={r.link.onKey} placeholder="Web address or DOI (leave empty to remove)" aria-label="Link" spellCheck={false} style={sx(`flex:1;min-width:220px;${INPUT}`)} />
                <button className="sb-primary" onClick={r.link.save} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:9px 13px;font:600 13px 'Hanken Grotesk';cursor:pointer")}>Save link</button>
                <button onClick={r.link.cancel} style={sx("background:transparent;border:0;color:var(--muted);font:500 13px 'Hanken Grotesk';cursor:pointer")}>Cancel</button>
              </div>
              {r.link.hasErr && <span style={sx('font-size:12.5px;color:var(--accent)')}>{r.link.err}</span>}
            </div>
          )}
          </React.Fragment>
        ))}
        {v.srcEmpty && <div style={sx("padding:14px 0;font:italic 400 17px/1.5 'Newsreader';color:var(--ink-4)")}>No sources yet. Add the book or paper you're reading.</div>}
      </div>
      <div style={sx('display:flex;flex-direction:column;gap:8px')}>
        <div style={sx('display:flex;gap:8px;flex-wrap:wrap;align-items:center;background:rgba(var(--glass),.5);border:1px dashed rgba(var(--ink-rgb),.2);border-radius:12px;padding:10px')}>
          <input value={sd.title} onChange={sd.onTitle} placeholder="Title" style={sx(`flex:2;min-width:160px;${INPUT}`)} />
          <input value={sd.author} onChange={sd.onAuthor} placeholder="Author" style={sx(`flex:1;min-width:130px;${INPUT}`)} />
          <input value={sd.year} onChange={sd.onYear} placeholder="Year" inputMode="numeric" style={sx(`width:70px;${INPUT}`)} />
          <input value={sd.url} onChange={sd.onUrl} onKeyDown={sd.onUrlKey} placeholder="Link (optional)" aria-label="Link (optional)" spellCheck={false} style={sx(`flex:2;min-width:180px;${INPUT}`)} />
          <select value={sd.kind} onChange={sd.onKind} style={sx('background:var(--surface);border:1px solid var(--edge);border-radius:8px;padding:9px 10px;font-size:14px')}>{['Book', 'Paper', 'Article', 'Report', 'Talk', 'Podcast'].map(k => <option key={k} value={k}>{k}</option>)}</select>
          <button className="sb-primary" onClick={sd.save} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:10px 14px;font:600 13px 'Hanken Grotesk';cursor:pointer")}>Add source</button>
        </div>
        {sd.hasErr && <span style={sx('font-size:12.5px;color:var(--accent)')}>{sd.err}</span>}
      </div>
    </Page>
  );
}

export function IndexView({ v }) {
  const { L } = v;
  return (
    <Page L={L} max={780} gap={22}>
      <Intro L={L} title="Index" max={540}>Entry points, not categories. A keyword points to one or two notes; the links and sequences do the rest.</Intro>
      <div style={sx('display:flex;flex-direction:column')}>
        {v.idxRows.map(e => (
          <div key={e.key} style={sx('display:grid;grid-template-columns:minmax(120px,200px) minmax(0,1fr) 24px;gap:14px;padding:12px 0;border-bottom:1px solid rgba(var(--ink-rgb),.07);align-items:baseline')}>
            <span style={sx("font:500 17px 'Newsreader'")}>{e.term}</span>
            <div style={sx('display:flex;flex-direction:column;gap:5px;min-width:0')}>
              {e.notes.map(n => <div key={n.id} style={sx('display:flex;gap:10px;align-items:baseline')}><a onClick={n.go} style={sx('display:flex;gap:10px;color:var(--ink);font-size:13.5px;flex:1;min-width:0')}><span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent);min-width:34px")}>{n.id}</span><span>{n.title}</span></a><button onClick={n.unpin} title="Remove from entry" style={sx('background:transparent;border:0;color:var(--faint);cursor:pointer;font-size:13px')}>×</button></div>)}
              {e.empty && <span style={sx('font-size:12.5px;color:var(--muted)')}>No notes yet. Add one from a note's side panel.</span>}
              {e.warnMany && <span style={sx('font-size:12px;color:var(--accent)')}>More than four notes here. Point to one entry note and let it link the rest.</span>}
            </div>
            <button onClick={e.remove} title="Remove entry" aria-label="Remove entry" style={sx(X_BTN)}>×</button>
          </div>
        ))}
        {v.idxEmpty && <div style={sx("padding:14px 0;font:italic 400 17px/1.5 'Newsreader';color:var(--ink-4)")}>No entries yet. Add a keyword you'd think to look up.</div>}
      </div>
      <div style={sx('display:flex;flex-direction:column;gap:6px')}>
        <div style={sx('display:flex;gap:8px;flex-wrap:wrap')}><input value={v.termDraft} onChange={v.onTerm} onKeyDown={v.onTermKey} placeholder="New keyword…" style={sx(`flex:1;min-width:180px;max-width:320px;${INPUT}`)} /><button className="sb-primary" onClick={v.addTerm} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:9px 14px;font:600 13px 'Hanken Grotesk';cursor:pointer")}>Add entry</button></div>
        {v.hasTermErr && <span style={sx('font-size:12.5px;color:var(--accent)')}>{v.termErr}</span>}
      </div>
    </Page>
  );
}
