import React from 'react';
import { sx } from '../sx.js';
import { Icon } from './icons.jsx';
import { NoteView } from './Note.jsx';
import { InboxView } from './Inbox.jsx';
import { CaptureView } from './Capture.jsx';
import { ReviewView } from './Review.jsx';
import { GraphView } from './Graph.jsx';
import { LitView, SourcesView, IndexView } from './Library.jsx';
import { ProjectsView } from './Projects.jsx';
import { Overlays } from './Overlays.jsx';

const Logo = ({ w = 22, h = 16 }) => <div style={sx(`width:${w}px;height:${h}px;border:1.5px solid var(--ink);border-radius:3px;border-top-width:4px;box-sizing:border-box`)} />;

function Sidebar({ v }) {
  const { L, me } = v;
  return (
    <aside style={sx(`display:${L.sideDisplay};position:${L.sidePos};top:${L.sideTop};left:${L.sideInset};bottom:${L.sideInset};width:${L.sideW};z-index:30;flex-direction:column;gap:16px;padding:16px 12px 12px;box-sizing:border-box;overflow-x:hidden;overflow-y:auto;animation:${L.narrow ? 'drawerIn .26s cubic-bezier(.22,.8,.24,1)' : 'sideIn .22s ease-out .06s'} both;border-radius:18px;background:${L.sideBg};backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:blur(24px) saturate(150%);border:1px solid rgba(var(--glass),.62);box-shadow:inset 0 1px 0 rgba(var(--glass),.75),0 12px 32px rgba(var(--shadow-rgb),.07)`)}>
      {/* fixed-width inner column: while the sidebar grows back it reveals its contents instead of reflowing them */}
      <div style={sx('min-width:226px;flex:1;min-height:0;display:flex;flex-direction:column;gap:16px')}>
        <div style={sx('display:flex;align-items:center;justify-content:space-between;padding:2px 6px 0 8px')}>
          <div style={sx('display:flex;align-items:center;gap:8px')}><Logo /><span style={sx("font:600 15px 'Hanken Grotesk'")}>Slipbox</span></div>
          {L.narrow && <button onClick={v.closeNav} aria-label="Close menu" style={sx('min-width:40px;min-height:40px;background:transparent;border:0;display:grid;place-items:center;cursor:pointer;color:var(--ink-4)')}><Icon n="close" /></button>}
          {L.canCollapse && <button onClick={v.toggleSide} title="Collapse sidebar  [" aria-label="Collapse sidebar" className="hv-glass" style={sx('width:30px;height:30px;display:grid;place-items:center;background:transparent;border:1px solid transparent;border-radius:8px;cursor:pointer;color:var(--ink-4)')}><Icon n="collapse" s={17} /></button>}
        </div>
        <button onClick={v.openPal} className="hv-w80" style={sx("display:flex;align-items:center;gap:8px;background:rgba(var(--glass),.55);border:1px solid rgba(var(--glass),.7);border-radius:10px;padding:9px 11px;font:400 13px 'Hanken Grotesk';color:var(--muted);cursor:pointer;text-align:left")}><Icon n="search" s={15} /><span style={sx('flex:1')}>Search or jump to ID</span><span style={sx("font:600 10.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;border:1px solid rgba(var(--ink-rgb),.15);border-radius:4px;padding:1px 5px")}>{L.mod}K</span></button>
        <button className="sb-primary" onClick={v.openCap} style={sx("display:flex;align-items:center;justify-content:space-between;background:var(--accent);color:var(--on-accent);border:0;border-radius:10px;padding:11px 12px;font:600 13px 'Hanken Grotesk';cursor:pointer;box-shadow:0 6px 16px rgba(var(--ink-rgb),.18)")}><span style={sx('display:flex;align-items:center;gap:7px')}><Icon n="plus" s={15} w={2.4} />Fleeting note</span><span style={sx("font:600 10.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;opacity:.75;border:1px solid rgba(var(--paper-rgb-3),.35);border-radius:4px;padding:1px 5px")}>N</span></button>
        <nav style={sx('display:flex;flex-direction:column;gap:1px;font-size:13.5px')}>
          {v.nav.map(it => (
            <div key={it.key} onClick={it.go} className="hv-w50" style={sx(`display:flex;justify-content:space-between;align-items:center;padding:8px 9px;border-radius:8px;cursor:pointer;background:${it.bg};font-weight:${it.weight};box-shadow:${it.shadow}`)}><span style={sx('display:flex;align-items:center;gap:9px')}><span style={sx(`color:${it.railColor}`)}><Icon n={it.glyph} s={17} /></span>{it.label}</span><span style={sx(`font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;background:${it.badgeBg};color:${it.badgeColor};padding:2px 6px;border-radius:4px`)}>{it.count}</span></div>
          ))}
        </nav>
        <div style={sx('border-top:1px solid rgba(var(--ink-rgb),.08);padding-top:12px;display:flex;flex-direction:column;gap:1px;font-size:13px;flex:1;min-height:80px;overflow:auto')}>
          <div style={sx('display:flex;justify-content:space-between;align-items:baseline;padding:0 9px 8px')}><span style={sx("font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted)")}>Sequence</span><a onClick={v.randomNote} style={sx('display:flex;align-items:center;gap:5px;font-size:12px;color:var(--ink-4)')} title="Open a random note">Random<Icon n="shuffle" s={13} /></a></div>
          {v.tree.map(t => (
            <div key={t.id} onClick={t.go} draggable onDragStart={t.drag} onContextMenu={t.menu} onKeyDown={t.key} tabIndex={0} role="link" aria-label={`${t.id} ${t.title}`} title="Drag onto a note's side panel to link it, or right-click" className={t.on ? undefined : 'hv-w50'} style={sx(`display:flex;gap:9px;align-items:baseline;padding:5px 8px 5px ${t.pad};border-radius:6px;cursor:pointer;background:${t.bg};font-weight:${t.weight}`)}><span style={sx(`font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:${t.idColor};flex:none;min-width:30px`)}>{t.id}</span><span style={sx('white-space:nowrap;overflow:hidden;text-overflow:ellipsis')}>{t.title}</span></div>
          ))}
          {v.treeEmpty && <span style={sx('padding:0 9px;font-size:12.5px;color:var(--muted)')}>Your first permanent note will appear here as <span style={sx("font-family:'Hanken Grotesk';font-weight:600;font-variant-numeric:tabular-nums")}>1</span>.</span>}
        </div>
        <div style={sx('position:relative')}>
          {me.menu && (
            <div style={sx("position:absolute;left:0;right:0;bottom:calc(100% + 8px);z-index:5;background:rgba(var(--paper-rgb),.97);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border:1px solid rgba(var(--glass),.8);box-shadow:0 18px 40px rgba(var(--shadow-rgb-2),.16);border-radius:14px;padding:6px;display:flex;flex-direction:column;font-size:13.5px;animation:rise .18s ease both")}>
              <div style={sx('padding:8px 10px 10px;border-bottom:1px solid rgba(var(--ink-rgb),.08);margin-bottom:4px;display:flex;flex-direction:column;gap:2px')}><span style={sx('font-weight:600')}>{me.name}</span><span style={sx('font-size:12px;color:var(--ink-4);overflow:hidden;text-overflow:ellipsis')}>{me.signedIn ? `${me.email} · ${me.syncText}` : me.syncText}</span></div>
              <div onClick={me.settings} className="hv-ink" style={sx('padding:9px 10px;border-radius:8px;cursor:pointer')}>Settings &amp; data</div>
              {me.syncOn && <div onClick={me.syncAction} className="hv-ink" style={sx('padding:9px 10px;border-radius:8px;cursor:pointer')}>{me.syncLabel}</div>}
              <div onClick={me.toggleTheme} className="hv-ink" style={sx('padding:9px 10px;border-radius:8px;cursor:pointer')}>{me.themeLabel}</div>
            <div onClick={me.exportJson} className="hv-ink" style={sx('padding:9px 10px;border-radius:8px;cursor:pointer')}>Download a backup</div>
              {me.canReveal && <div onClick={me.reveal} className="hv-ink" style={sx('padding:9px 10px;border-radius:8px;cursor:pointer')}>Show data file</div>}
            </div>
          )}
          <button onClick={me.toggle} className="hv-w65" style={sx('width:100%;display:flex;align-items:center;gap:10px;padding:8px;border-radius:12px;background:rgba(var(--glass),.4);border:1px solid rgba(var(--glass),.6);cursor:pointer;text-align:left')}>
            <span style={sx("flex:none;width:30px;height:30px;border-radius:50%;background:var(--sel-fill);color:var(--sel-label);display:grid;place-items:center;font:600 12px 'Hanken Grotesk'")}>{me.initials}</span>
            <span style={sx('flex:1;min-width:0;display:flex;flex-direction:column;gap:1px')}><span style={sx("font:600 13px 'Hanken Grotesk';white-space:nowrap;overflow:hidden;text-overflow:ellipsis")}>{me.name}</span><span style={sx('display:flex;align-items:center;gap:6px;font-size:11.5px;color:var(--ink-4)')}><span style={sx(`width:6px;height:6px;border-radius:50%;background:${me.syncColor}`)} />{me.syncText}</span></span>
            <span style={sx('color:var(--muted);font-size:12px')}>⋯</span>
          </button>
        </div>
      </div>
    </aside>
  );
}

function Rail({ v }) {
  const { me, L } = v;
  return (
    <aside style={sx('position:relative;z-index:30;display:flex;flex-direction:column;align-items:center;gap:6px;padding:12px 0;box-sizing:border-box;border-radius:18px;background:rgba(var(--side-rgb),.5);backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:blur(24px) saturate(150%);border:1px solid rgba(var(--glass),.62);box-shadow:inset 0 1px 0 rgba(var(--glass),.75),0 12px 32px rgba(var(--shadow-rgb),.07);overflow-x:hidden;overflow-y:auto;animation:sideIn .2s ease-out .06s both')}>
      <button onClick={v.toggleSide} title="Expand sidebar  [" aria-label="Expand sidebar" className="hv-w60" style={sx('width:40px;height:40px;flex:none;display:grid;place-items:center;background:transparent;border:0;border-radius:10px;cursor:pointer')}><Logo w={20} h={15} /></button>
      <button onClick={v.openPal} title={`Search  ${L.mod}K`} aria-label="Search" className="hv-w80" style={sx('width:40px;height:40px;flex:none;display:grid;place-items:center;background:rgba(var(--glass),.5);border:1px solid rgba(var(--glass),.7);border-radius:10px;cursor:pointer;color:var(--ink-4)')}><Icon n="search" s={19} /></button>
      <button className="sb-primary" onClick={v.openCap} title="Fleeting note  N" aria-label="New fleeting note" style={sx('width:40px;height:40px;flex:none;border-radius:12px;display:grid;place-items:center;background:var(--accent);color:var(--on-accent);border:0;cursor:pointer;box-shadow:0 6px 16px rgba(var(--ink-rgb),.18)')}><Icon n="plus" s={19} w={2.2} /></button>
      <div style={sx('width:28px;height:1px;flex:none;background:rgba(var(--ink-rgb),.1);margin:6px 0')} />
      {v.nav.map(it => (
        <button key={it.key} onClick={it.go} title={it.tip} aria-label={it.label} className="hv-w60" style={sx(`position:relative;width:40px;height:40px;flex:none;display:grid;place-items:center;border:0;border-radius:10px;background:${it.railBg};color:${it.railColor};cursor:pointer`)}><Icon n={it.glyph} s={19} />{it.hasDot && <span style={sx(`position:absolute;top:7px;right:7px;width:7px;height:7px;border-radius:50%;background:${it.dotBg};box-shadow:0 0 0 2px rgba(var(--side-rgb),.9)`)} />}</button>
      ))}
      <div style={sx('flex:1')} />
      <button className="sb-primary" onClick={me.settings} title={`${me.name} · ${me.syncText}`} aria-label="Profile and settings" style={sx("position:relative;width:34px;height:34px;flex:none;border-radius:50%;background:var(--accent);color:var(--on-accent);border:0;font:600 12px 'Hanken Grotesk';cursor:pointer")}>{me.initials}<span style={sx(`position:absolute;right:-1px;bottom:-1px;width:9px;height:9px;border-radius:50%;background:${me.syncColor};border:2px solid var(--paper-2);box-sizing:border-box`)} /></button>
    </aside>
  );
}

export function Shell({ v }) {
  if (v.booting) return <div style={sx('height:100vh;background:var(--bg)')} />;
  const { L, banner, is } = v;
  return (
    <div style={sx(`position:relative;height:100vh;display:grid;grid-template-columns:${L.mainCols};gap:${L.pad};padding:${L.padTop} ${L.pad} ${L.pad};box-sizing:border-box;background:var(--bg);overflow:hidden;transition:grid-template-columns .32s cubic-bezier(.22,.8,.24,1)`)}>
      {L.titleBar && <div className="drag" style={sx('position:fixed;top:0;left:0;right:0;height:38px;z-index:20')} />}
      {L.navOverlay && <div onClick={v.closeNav} style={sx('position:fixed;inset:0;z-index:25;background:rgba(var(--scrim-rgb),.2);animation:fade .2s ease both')} />}
      <Sidebar v={v} />
      {L.rail && <Rail v={v} />}
      <div style={sx(`position:relative;z-index:1;min-width:0;min-height:0;display:flex;flex-direction:column;gap:${L.pad}`)}>
        {L.tablet && (
          <div style={sx('display:flex;align-items:center;justify-content:space-between;gap:8px;padding:4px 6px;border-radius:14px;background:rgba(var(--paper-rgb-2),.58);backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:blur(24px) saturate(150%);border:1px solid rgba(var(--glass),.62)')}>
            <button onClick={v.openNav} aria-label="Open menu" style={sx('min-width:44px;min-height:44px;display:grid;place-items:center;background:transparent;border:0;cursor:pointer')}><Icon n="menu" s={20} /></button>
            <span style={sx("font:600 14px 'Hanken Grotesk'")}>{v.viewTitle}</span>
            <div style={sx('display:flex;gap:4px')}><button onClick={v.openPal} aria-label="Search" style={sx('min-width:44px;min-height:44px;display:grid;place-items:center;background:transparent;border:0;cursor:pointer')}><Icon n="search" s={20} /></button><button className="sb-primary" onClick={v.openCap} aria-label="New fleeting note" style={sx('min-width:44px;min-height:44px;display:grid;place-items:center;border-radius:12px;background:var(--accent);color:var(--on-accent);border:0;cursor:pointer')}><Icon n="plus" s={20} w={2.2} /></button></div>
          </div>
        )}
        {banner.show && (
          <div style={sx(`display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap;padding:9px 14px;border-radius:12px;font-size:13px;background:${banner.bg};border:1px solid ${banner.border};color:${banner.color}`)}><span>{banner.text}</span>{banner.hasAction && <a onClick={banner.run} style={sx('font-weight:600')}>{banner.label}</a>}</div>
        )}
        <div key={L.viewKey} style={sx(`flex:1;min-height:0;display:flex;flex-direction:column;gap:${L.pad};animation:viewIn .24s ease-out both`)}>
          {is.note && <NoteView v={v} />}
          {is.inbox && <InboxView v={v} />}
          {is.capture && <CaptureView v={v} />}
          {is.review && <ReviewView v={v} />}
          {is.graph && <GraphView v={v} />}
          {is.lit && <LitView v={v} />}
          {is.sources && <SourcesView v={v} />}
          {is.index && <IndexView v={v} />}
          {is.projects && <ProjectsView v={v} />}
        </div>
        {L.showTabs && (
          <nav style={sx('flex:none;display:grid;grid-template-columns:repeat(5,1fr);gap:2px;padding:6px 6px calc(6px + env(safe-area-inset-bottom));border-radius:18px;background:rgba(var(--paper-rgb-2),.7);backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:blur(24px) saturate(150%);border:1px solid rgba(var(--glass),.7);box-shadow:inset 0 1px 0 rgba(var(--glass),.75),0 8px 24px rgba(var(--shadow-rgb),.08)')}>
            {v.tabs.map(t => (
              <button key={t.key} onClick={t.go} style={sx(`position:relative;min-height:52px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;border:0;border-radius:12px;background:${t.bg};color:${t.color};font:${t.weight} 10.5px 'Hanken Grotesk';cursor:pointer`)}><Icon n={t.glyph} s={21} />{t.label}{t.hasBadge && <span style={sx(`position:absolute;top:5px;right:calc(50% - 22px);font:600 9.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;background:${t.badgeBg};color:var(--ink);padding:1px 4px;border-radius:6px`)}>{t.badge}</span>}</button>
            ))}
          </nav>
        )}
      </div>
      <Overlays v={v} />
    </div>
  );
}
