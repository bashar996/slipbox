import React from 'react';
import { sx } from '../sx.js';
import { LABEL } from './common.js';

// Capture-first home for narrow windows (below 640px). Voice input from the design is left out:
// Electron has no speech-recognition service.
export function CaptureView({ v }) {
  const { C, me } = v;
  return (
    <main style={sx('flex:1;min-height:0;overflow:auto;background:rgba(var(--paper-rgb),.8);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border:1px solid rgba(var(--glass),.78);box-shadow:inset 0 1px 0 rgba(var(--glass),.9),0 16px 44px rgba(var(--shadow-rgb),.09);border-radius:20px')}>
      <div style={sx('padding:26px 18px 24px;max-width:560px;margin:0 auto;box-sizing:border-box;display:flex;flex-direction:column;gap:18px;animation:settle .42s cubic-bezier(.22,.8,.24,1) both')}>
        <div style={sx('display:flex;justify-content:space-between;align-items:center')}><span style={sx(LABEL)}>{C.greeting}</span><span style={sx('display:flex;align-items:center;gap:6px;font-size:11.5px;color:var(--ink-4)')}><span style={sx(`width:6px;height:6px;border-radius:50%;background:${me.syncColor}`)} />{me.syncText}</span></div>
        <h1 style={sx("margin:0;font:500 28px/1.15 'Newsreader'")}>What just occurred to you?</h1>
        <div style={sx('display:flex;flex-direction:column;gap:10px')}>
          <textarea value={C.text} onChange={C.onText} placeholder="Don't polish it. Just catch it." style={sx("field-sizing:content;min-height:150px;resize:none;background:var(--hl);border:0;border-radius:8px;padding:16px;font:400 19px/1.45 'Newsreader';outline:0;box-shadow:0 8px 22px rgba(var(--shadow-rgb-3),.12)")} />
          <div style={sx('display:flex;gap:10px')}>
            <button className="sb-primary" onClick={C.save} disabled={C.canSaveNot} style={sx(`flex:1;min-height:52px;border-radius:12px;border:0;background:var(--accent);color:var(--on-accent);font:600 15px 'Hanken Grotesk';cursor:pointer;opacity:${C.saveOpacity}`)}>Save to inbox</button>
          </div>
        </div>
        <div onClick={C.process} style={sx('display:flex;justify-content:space-between;align-items:center;gap:12px;padding:14px 16px;min-height:52px;box-sizing:border-box;border-radius:14px;background:rgba(var(--glass),.6);border:1px solid rgba(var(--glass),.8);cursor:pointer')}><span style={sx('display:flex;align-items:center;gap:10px')}><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;background:var(--hl);padding:2px 7px;border-radius:4px")}>{C.inboxCount}</span><span style={sx('font-weight:600;font-size:14px')}>{C.inboxText}</span></span><span style={sx('font-size:13px;color:var(--accent);font-weight:600')}>Process ›</span></div>
        {C.hasRecent && (
          <div style={sx('display:flex;flex-direction:column;gap:8px')}><span style={sx(LABEL)}>Recent slips</span>
            {C.recent.map(r => <div key={r.key} style={sx('display:flex;justify-content:space-between;gap:12px;padding:10px 12px;border-radius:8px;background:rgba(var(--slip-rgb),.7)')}><span style={sx("font:400 15px/1.35 'Newsreader';overflow-wrap:anywhere")}>{r.text}</span><span style={sx("flex:none;font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--ink-4)")}>{r.when}</span></div>)}
          </div>
        )}
        {C.hasLast && <div onClick={C.openLast} style={sx('display:flex;flex-direction:column;gap:4px;padding:14px 16px;border-radius:14px;border:1px solid rgba(var(--ink-rgb),.1);cursor:pointer')}><span style={sx(LABEL)}>Jump back in</span><span style={sx('display:flex;gap:10px;align-items:baseline')}><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{C.lastId}</span><span style={sx("font:500 16px/1.3 'Newsreader'")}>{C.lastTitle}</span></span></div>}
      </div>
    </main>
  );
}
