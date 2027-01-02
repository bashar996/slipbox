import React from 'react';
import { sx } from '../sx.js';
import { Icon } from './icons.jsx';
import { LABEL } from './common.js';

const BACK = 'backdrop-filter:blur(3px);-webkit-backdrop-filter:blur(3px);display:flex;justify-content:center;animation:fade .15s ease both';
const GHOST = "background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:10px;padding:10px 14px;font:500 13px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer";
const DATA_BTN = "background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:9px 13px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer";

function Capture({ v }) {
  const { cap, L } = v;
  return (
    <div onClick={cap.close} style={sx(`position:fixed;inset:0;z-index:50;background:rgba(var(--scrim-rgb),.16);${BACK};align-items:${L.modalAlign};padding:${L.modalPad}`)}>
      <div onClick={cap.stop} role="dialog" aria-label="Fleeting note" style={sx(`width:100%;max-width:540px;box-sizing:border-box;background:rgba(var(--paper-rgb),.82);backdrop-filter:blur(28px) saturate(160%);-webkit-backdrop-filter:blur(28px) saturate(160%);border:1px solid rgba(var(--glass),.8);box-shadow:inset 0 1px 0 rgba(var(--glass),.9),0 30px 80px rgba(var(--shadow-rgb-2),.25);border-radius:${L.modalRadius};padding:18px;display:flex;flex-direction:column;gap:12px;animation:rise .2s ease both`)}>
        <div style={sx('display:flex;justify-content:space-between;align-items:baseline')}><span style={sx("font:600 13px 'Hanken Grotesk'")}>Fleeting note</span><span style={sx('font-size:12px;color:var(--muted)')}>Don't polish it. Just catch it.</span></div>
        <textarea ref={cap.ref} value={cap.text} onChange={cap.onText} onKeyDown={cap.onKey} placeholder="What just occurred to you?" style={sx("field-sizing:content;min-height:96px;max-height:50vh;resize:none;background:var(--hl);border:0;border-radius:6px;padding:14px 16px;font:400 18px/1.45 'Newsreader';outline:0;box-shadow:0 6px 18px rgba(var(--shadow-rgb-3),.12)")} />
        <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px')}><span style={sx("font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{cap.hint}</span><div style={sx('display:flex;gap:8px')}><button className="sb-primary" onClick={cap.save} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:10px;padding:9px 16px;font:600 13px 'Hanken Grotesk';cursor:pointer")}>Save to inbox</button></div></div>
      </div>
    </div>
  );
}

function Palette({ v }) {
  const { pal } = v;
  return (
    <div onClick={pal.close} style={sx(`position:fixed;inset:0;z-index:55;background:rgba(var(--scrim-rgb),.16);${BACK};align-items:flex-start;padding:10vh 12px 12px`)}>
      <div onClick={pal.stop} role="dialog" aria-label="Search" style={sx('width:100%;max-width:620px;max-height:72vh;display:flex;flex-direction:column;background:rgba(var(--paper-rgb),.86);backdrop-filter:blur(28px) saturate(160%);-webkit-backdrop-filter:blur(28px) saturate(160%);border:1px solid rgba(var(--glass),.8);box-shadow:inset 0 1px 0 rgba(var(--glass),.9),0 30px 80px rgba(var(--shadow-rgb-2),.25);border-radius:18px;overflow:hidden;animation:rise .18s ease both')}>
        <div style={sx('display:flex;align-items:center;gap:10px;padding:14px 16px;border-bottom:1px solid rgba(var(--ink-rgb),.08)')}><span style={sx('color:var(--muted)')}><Icon n="search" s={18} /></span><input ref={pal.ref} value={pal.q} onChange={pal.onQ} onKeyDown={pal.onKey} placeholder="Search notes, sources, index… or type an ID like 2a1" style={sx("flex:1;min-width:0;border:0;outline:0;background:transparent;font:400 17px 'Hanken Grotesk'")} /><span style={sx("font:600 10.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted);border:1px solid rgba(var(--ink-rgb),.15);border-radius:4px;padding:1px 5px")}>esc</span></div>
        <div style={sx('overflow:auto;padding:6px')}>
          {pal.items.map((r, i) => (
            <div key={i} style={sx('display:flex;flex-direction:column')}>
              {r.showGroup && <div style={sx("font:600 10px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted);padding:10px 10px 4px")}>{r.group}</div>}
              <div onClick={r.run} onMouseMove={r.hover} style={sx(`display:grid;grid-template-columns:48px minmax(0,1fr);gap:10px;align-items:baseline;padding:9px 10px;border-radius:10px;cursor:pointer;background:${r.bg}`)}><span style={sx("font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent);white-space:nowrap;overflow:hidden;text-overflow:ellipsis")}>{r.kind}</span><span style={sx('display:flex;flex-direction:column;gap:2px;min-width:0')}><span style={sx('font-size:14px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap')}>{r.label}</span>{r.hasSub && <span style={sx("font:italic 400 13px/1.35 'Newsreader';color:var(--ink-4);overflow:hidden;text-overflow:ellipsis;white-space:nowrap")}>{r.sub}</span>}</span></div>
            </div>
          ))}
          {pal.empty && <div style={sx('padding:22px 14px;font-size:13.5px;line-height:1.5;color:var(--ink-4)')}>{pal.emptyText}</div>}
        </div>
        <div style={sx("display:flex;gap:14px;padding:9px 16px;border-top:1px solid rgba(var(--ink-rgb),.08);font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}><span>↑↓ move</span><span>↵ open</span><span>N capture</span><span>F focus</span></div>
      </div>
    </div>
  );
}

function Split({ v }) {
  const { SP, L } = v;
  const area = "field-sizing:content;resize:none;background:var(--surface);border:1px solid var(--rule);border-radius:10px;padding:12px;font:400 15.5px/1.55 'Newsreader';outline:0";
  return (
    <div onClick={SP.cancel} style={sx(`position:fixed;inset:0;z-index:55;background:rgba(var(--scrim-rgb),.18);${BACK};align-items:${L.modalAlign};padding:${L.modalPad}`)}>
      <div onClick={SP.stop} role="dialog" aria-label="Split into two notes" style={sx(`width:100%;max-width:860px;max-height:${L.modalMaxH};overflow:auto;box-sizing:border-box;background:rgba(var(--paper-rgb),.9);backdrop-filter:blur(28px);-webkit-backdrop-filter:blur(28px);border:1px solid rgba(var(--glass),.8);box-shadow:0 30px 80px rgba(var(--shadow-rgb-2),.25);border-radius:${L.modalRadius};padding:22px;display:flex;flex-direction:column;gap:16px;animation:rise .2s ease both`)}>
        <div style={sx('display:flex;flex-direction:column;gap:4px')}><span style={sx("font:500 22px/1.25 'Newsreader'")}>Split into two notes</span><span style={sx('font-size:13px;color:var(--ink-4)')}>Keep one idea per note. The second becomes the next note in this sequence and links back.</span></div>
        <div style={sx(`display:grid;grid-template-columns:${L.splitCols};gap:14px`)}>
          <div style={sx('display:flex;flex-direction:column;gap:8px')}><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{SP.id} keeps</span><textarea value={SP.a} onChange={SP.onA} style={sx(`${area};min-height:180px`)} /></div>
          <div style={sx('display:flex;flex-direction:column;gap:8px')}><span style={sx("font:600 12px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{SP.newId} new</span><input value={SP.title} onChange={SP.onTitle} placeholder="State the second idea as a claim" style={sx("background:var(--surface);border:1px solid var(--edge);border-radius:10px;padding:10px 12px;font:500 16px 'Newsreader';outline:0")} /><textarea value={SP.b} onChange={SP.onB} placeholder="Move the second idea here." style={sx(`${area};min-height:130px`)} /></div>
        </div>
        <div style={sx('display:flex;justify-content:flex-end;gap:8px')}><button onClick={SP.cancel} style={sx(GHOST)}>Cancel</button><button className="sb-primary" onClick={SP.ok} disabled={SP.disabled} style={sx(`background:var(--accent);color:var(--on-accent);border:0;border-radius:10px;padding:10px 16px;font:600 13px 'Hanken Grotesk';cursor:pointer;opacity:${SP.opacity}`)}>Split</button></div>
      </div>
    </div>
  );
}

const FIELD = 'background:var(--surface);border:1px solid var(--rule);border-radius:10px;padding:11px 12px;font-size:14.5px;outline:0;min-width:0';
const PRIMARY = "min-height:42px;background:var(--accent);color:var(--on-accent);border:0;border-radius:10px;padding:0 16px;font:600 13.5px 'Hanken Grotesk';cursor:pointer";
const SECONDARY = "min-height:42px;background:rgba(var(--glass),.7);border:1px solid var(--rule);border-radius:10px;padding:0 16px;font:600 13.5px 'Hanken Grotesk';cursor:pointer;color:var(--ink)";
const busyLabel = (a, key, idle, busy) => a.busy === key ? busy : idle;

// Settings → Account & sync: sign in (Google, an email link, or a password) to keep the box in step across computers.
function Account({ a }) {
  if (!a.configured) return (
    <section style={sx('display:flex;flex-direction:column;gap:8px')}>
      <span style={sx(LABEL)}>Account &amp; sync</span>
      <span style={sx('font-size:13px;line-height:1.5;color:var(--ink-4)')}>Sync isn't set up in this build. Add your Firebase project's settings (see FIREBASE.md) and rebuild to sync across computers.</span>
    </section>
  );
  const msg = a.hasError ? <span role="alert" style={sx('font-size:12.5px;color:var(--accent)')}>{a.error}</span> : a.hasInfo ? <span role="status" style={sx('font-size:12.5px;color:var(--ink-3)')}>{a.info}</span> : null;
  if (a.signedIn) return (
    <section style={sx('display:flex;flex-direction:column;gap:10px')}>
      <span style={sx(LABEL)}>Account &amp; sync</span>
      <div style={sx('display:flex;align-items:center;gap:12px;padding:12px;border-radius:12px;background:rgba(var(--glass),.55);border:1px solid rgba(var(--glass),.8)')}>
        <span style={sx("flex:none;width:36px;height:36px;border-radius:50%;background:var(--sel-fill);color:var(--sel-label);display:grid;place-items:center;font:600 13px 'Hanken Grotesk'")}>{a.initials}</span>
        <span style={sx('flex:1;min-width:0;display:flex;flex-direction:column;gap:2px')}>
          <span style={sx('font-weight:600;font-size:14px;overflow:hidden;text-overflow:ellipsis')}>{a.email}</span>
          <span style={sx('display:flex;align-items:center;gap:6px;font-size:12.5px;color:var(--ink-4)')}><span style={sx(`width:7px;height:7px;border-radius:50%;background:${a.statusColor}`)} />{a.statusText} · {a.via}</span>
        </span>
        <button onClick={a.signOut} style={sx("background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:8px 12px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>Sign out</button>
      </div>
      <span style={sx('font-size:12.5px;color:var(--ink-4)')}>Every computer signed in to this account shares the same slip-box. Signing out keeps the notes on this computer.</span>
      {msg}
    </section>
  );
  if (!a.checked) return null;
  return (
    <section style={sx('display:flex;flex-direction:column;gap:10px')}>
      <span style={sx(LABEL)}>Account &amp; sync</span>
      <span style={sx('font-size:13px;line-height:1.5;color:var(--ink-3)')}>Sign in to keep your slip-box in sync across your computers. Your notes stay on this computer too.</span>
      {a.google && <button onClick={a.doGoogle} disabled={!!a.busy} style={sx(SECONDARY)}>{busyLabel(a, 'google', 'Continue with Google', 'Finish in your browser…')}</button>}
      {a.google && <div style={sx('display:flex;align-items:center;gap:10px;font-size:12px;color:var(--muted)')}><div style={sx('flex:1;height:1px;background:rgba(var(--ink-rgb),.1)')} />or<div style={sx('flex:1;height:1px;background:rgba(var(--ink-rgb),.1)')} /></div>}
      {a.sent && a.linkMode ? <>
        <div style={sx("font:500 19px/1.3 'Newsreader'")}>Check your inbox</div>
        <span style={sx('font-size:13px;line-height:1.5;color:var(--ink-3)')}>We sent a sign-in link to <b>{a.formEmail}</b>. Open it on this computer while Slipbox is open, and you'll be signed in here. Or paste the link:</span>
        <div style={sx('display:flex;gap:8px;flex-wrap:wrap')}>
          <input aria-label="Sign-in link" value={a.paste} onChange={a.onPaste} placeholder="Paste the link from the email" style={sx(`${FIELD};flex:1;min-width:200px`)} />
          <button onClick={a.doPaste} disabled={!!a.busy || !a.paste.trim()} style={sx(`${PRIMARY};opacity:${a.paste.trim() ? 1 : .35}`)}>{busyLabel(a, 'paste', 'Sign in', 'Signing in…')}</button>
        </div>
        <div style={sx('display:flex;justify-content:space-between;font-size:13px')}><a onClick={a.differentEmail} style={sx('color:var(--ink-4)')}>Use a different email</a><a onClick={a.doLink}>{busyLabel(a, 'link', 'Send again', 'Sending…')}</a></div>
      </> : <>
        <input aria-label="Email" type="email" autoComplete="email" value={a.formEmail} onChange={a.onEmail} onKeyDown={a.onKey} placeholder="you@example.com" style={sx(FIELD)} />
        {a.passwordMode && <input aria-label="Password" type="password" autoComplete="current-password" value={a.password} onChange={a.onPassword} onKeyDown={a.onKey} placeholder="Password" style={sx(FIELD)} />}
        {a.linkMode && <button onClick={a.doLink} disabled={!!a.busy} style={sx(PRIMARY)}>{busyLabel(a, 'link', 'Email me a sign-in link', 'Sending…')}</button>}
        {a.passwordMode && <div style={sx('display:flex;gap:8px;flex-wrap:wrap')}>
          <button onClick={a.doSignIn} disabled={!!a.busy} style={sx(`${PRIMARY};flex:1`)}>{busyLabel(a, 'signin', 'Sign in', 'Signing in…')}</button>
          <button onClick={a.doSignUp} disabled={!!a.busy} style={sx(`${SECONDARY};flex:1`)}>{busyLabel(a, 'signup', 'Create account', 'Creating…')}</button>
        </div>}
        <div style={sx('display:flex;justify-content:space-between;gap:10px;font-size:13px')}>
          {a.linkMode ? <a onClick={a.usePassword} style={sx('color:var(--ink-4)')}>Use a password instead</a> : <a onClick={a.useLink} style={sx('color:var(--ink-4)')}>Email me a link instead</a>}
          {a.passwordMode && <a onClick={a.doReset}>{busyLabel(a, 'reset', 'Forgot password?', 'Sending…')}</a>}
        </div>
      </>}
      {msg}
    </section>
  );
}

function Settings({ v }) {
  const { ST, L } = v;
  return (
    <div onClick={ST.close} style={sx(`position:fixed;inset:0;z-index:52;background:rgba(var(--scrim-rgb),.18);${BACK};align-items:${L.modalAlign};padding:${L.modalPad}`)}>
      <div onClick={ST.stop} role="dialog" aria-label="Settings" style={sx(`width:100%;max-width:580px;max-height:${L.modalMaxH};overflow:auto;box-sizing:border-box;background:rgba(var(--paper-rgb),.92);backdrop-filter:blur(28px);-webkit-backdrop-filter:blur(28px);border:1px solid rgba(var(--glass),.8);box-shadow:0 30px 80px rgba(var(--shadow-rgb-2),.25);border-radius:${L.modalRadius};padding:24px;display:flex;flex-direction:column;gap:22px;animation:rise .2s ease both`)}>
        <div style={sx('display:flex;justify-content:space-between;align-items:center')}><span style={sx("font:500 24px 'Newsreader'")}>Settings</span><button onClick={ST.close} aria-label="Close" style={sx('min-width:40px;min-height:40px;background:transparent;border:0;font-size:18px;cursor:pointer;color:var(--ink-4)')}>×</button></div>
        <Account a={ST.acc} />
        <section style={sx('display:flex;flex-direction:column;gap:10px')}>
          <span style={sx(LABEL)}>You</span>
          <label style={sx('display:flex;flex-direction:column;gap:5px;font-size:12.5px;color:var(--ink-3)')}>Name<input value={ST.name} onChange={ST.onName} placeholder="What should Slipbox call you?" style={sx('background:var(--surface);border:1px solid var(--edge);border-radius:8px;padding:9px 10px;font-size:14px;outline:0')} /></label>
        </section>
        <section style={sx('display:flex;flex-direction:column;gap:10px')}>
          <span style={sx(LABEL)}>Appearance</span>
          <div role="radiogroup" aria-label="Appearance" style={sx('display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:2px;padding:3px;border-radius:12px;background:rgba(var(--ink-rgb),.06);border:1px solid rgba(var(--ink-rgb),.08)')}>
            {ST.appearance.map(o => <button key={o.key} role="radio" aria-checked={o.on} onClick={o.pick} style={sx(`min-height:36px;border:0;border-radius:9px;background:${o.bg};color:${o.color};font:600 13px 'Hanken Grotesk';cursor:pointer`)}>{o.label}</button>)}
          </div>
        </section>
        <section style={sx('display:flex;flex-direction:column;gap:10px')}>
          <span style={sx(LABEL)}>Method coaching</span>
          <div style={sx('display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:8px')}>
            {ST.coach.map(c => <button key={c.key} onClick={c.pick} style={sx(`text-align:left;display:flex;flex-direction:column;gap:3px;padding:11px 12px;border-radius:10px;border:1px solid rgba(var(--ink-rgb),.12);background:${c.bg};color:${c.color};cursor:pointer`)}><span style={sx("font:600 13.5px 'Hanken Grotesk'")}>{c.label}</span><span style={sx(`font-size:12px;line-height:1.35;color:${c.subColor}`)}>{c.sub}</span></button>)}
          </div>
        </section>
        <section style={sx('display:flex;flex-direction:column;gap:10px')}>
          <span style={sx(LABEL)}>Your data</span>
          <span style={sx('font-size:13px;color:var(--ink-3)')}>{ST.stats}</span>
          <div style={sx('display:flex;flex-direction:column;gap:3px;font-size:12.5px;color:var(--ink-4)')}><span>{ST.where}</span>{ST.dataPath && <span style={sx("font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted);overflow-wrap:anywhere")}>{ST.dataPath}{ST.canReveal && <> · <a onClick={ST.reveal} style={sx("font-family:'Hanken Grotesk';font-size:12px;font-weight:600")}>Show in folder</a></>}</span>}</div>
          <div style={sx('display:flex;gap:8px;flex-wrap:wrap')}>
            <button className="sb-primary" onClick={ST.exportJson} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:8px;padding:9px 13px;font:600 12.5px 'Hanken Grotesk';cursor:pointer")}>Download backup (.json)</button>
            <button onClick={ST.exportMd} style={sx(DATA_BTN)}>Export as Markdown</button>
            <label style={sx("display:inline-flex;align-items:center;background:transparent;border:1px solid rgba(var(--ink-rgb),.16);border-radius:8px;padding:9px 13px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer")}>Import backup…<input type="file" accept="application/json,.json" onChange={ST.onImport} style={sx('display:none')} /></label>
          </div>
          {ST.hasImportErr && <span style={sx('font-size:12.5px;color:var(--accent)')}>{ST.importErr}</span>}
        </section>
        <section style={sx('display:flex;flex-direction:column;gap:10px;border-top:1px solid rgba(var(--ink-rgb),.08);padding-top:16px')}>
          <div style={sx('display:flex;gap:8px;flex-wrap:wrap')}>
            <button onClick={ST.sample} style={sx(DATA_BTN)}>Load the sample slip-box</button>
            <button onClick={ST.wipe} style={sx("background:transparent;border:1px solid rgba(var(--accent-rgb),.3);border-radius:8px;padding:9px 13px;font:500 12.5px 'Hanken Grotesk';color:var(--accent);cursor:pointer")}>Delete all notes</button>
          </div>
        </section>
      </div>
    </div>
  );
}

function Confirm({ v }) {
  const { CF } = v;
  return (
    <div onClick={CF.cancel} style={sx(`position:fixed;inset:0;z-index:60;background:rgba(var(--scrim-rgb),.22);${BACK};align-items:center;padding:16px`)}>
      <div onClick={CF.stop} role="alertdialog" aria-label={CF.title} style={sx('width:100%;max-width:420px;box-sizing:border-box;background:rgba(var(--paper-rgb),.95);backdrop-filter:blur(28px);-webkit-backdrop-filter:blur(28px);border:1px solid rgba(var(--glass),.8);box-shadow:0 30px 80px rgba(var(--shadow-rgb-2),.28);border-radius:18px;padding:22px;display:flex;flex-direction:column;gap:14px;animation:rise .18s ease both')}>
        <span style={sx("font:500 21px/1.25 'Newsreader'")}>{CF.title}</span>
        <p style={sx('margin:0;font-size:13.5px;line-height:1.55;color:var(--ink-3)')}>{CF.body}</p>
        {CF.needsText && <label style={sx('display:flex;flex-direction:column;gap:6px;font-size:12.5px;color:var(--ink-3)')}><span>Type <b>{CF.requireText}</b> to confirm</span><input autoFocus value={CF.typed} onChange={CF.onTyped} onKeyDown={e => { if (e.key === 'Enter') CF.run(); }} style={sx('background:var(--surface);border:1px solid var(--rule);border-radius:8px;padding:9px 10px;font-size:14px;outline:0')} /></label>}
        <div style={sx('display:flex;justify-content:flex-end;gap:8px')}><button onClick={CF.cancel} style={sx(GHOST)}>Cancel</button><button onClick={CF.run} disabled={CF.disabled} autoFocus={!CF.needsText} style={sx(`background:${CF.okBg};color:${CF.okColor};border:0;border-radius:10px;padding:10px 16px;font:600 13px 'Hanken Grotesk';cursor:pointer;opacity:${CF.opacity}`)}>{CF.ok}</button></div>
      </div>
    </div>
  );
}

function LinkSheet({ v }) {
  const { LS } = v;
  return (
    <div onClick={LS.cancel} style={sx(`position:fixed;inset:0;z-index:60;background:rgba(var(--scrim-rgb),.22);${BACK};align-items:flex-start;padding:12vh 16px 16px`)}>
      <div onClick={LS.stop} role="dialog" aria-modal="true" aria-labelledby="ls-title" style={sx('width:100%;max-width:480px;box-sizing:border-box;background:rgba(var(--paper-rgb),.95);backdrop-filter:blur(28px);-webkit-backdrop-filter:blur(28px);border:1px solid rgba(var(--glass),.8);box-shadow:0 30px 80px rgba(var(--shadow-rgb-2),.28);border-radius:16px;padding:20px;display:flex;flex-direction:column;gap:14px;animation:rise .18s ease both')}>
        <span id="ls-title" style={sx("font:500 21px/1.25 'Newsreader'")}>Why are they linked?</span>
        <div style={sx('display:grid;grid-template-columns:auto 1fr;gap:4px 10px;font-size:13px;align-items:baseline')}>
          <span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{LS.from}</span><span>{LS.fromTitle}</span>
          <span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>→ {LS.to}</span><span>{LS.toTitle}</span>
        </div>
        <textarea autoFocus value={LS.reason} onChange={LS.onReason} onKeyDown={LS.onKey} aria-label="Reason for the link" placeholder="Say why in a sentence. You'll thank yourself in a year." rows={3} style={sx("resize:vertical;background:var(--surface);border:1px solid var(--edge);border-radius:10px;padding:10px 12px;font:italic 400 15px/1.4 'Newsreader';color:var(--ink);outline-offset:2px")} />
        <div style={sx('display:flex;flex-direction:column;gap:6px')}>
          <span id="ls-type" style={sx("font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted)")}>Type · optional</span>
          <div role="radiogroup" aria-labelledby="ls-type" style={sx('display:flex;gap:6px;flex-wrap:wrap')}>
            {LS.types.map(t => <button key={t.key} role="radio" aria-checked={t.on} onClick={t.pick} style={sx(`display:flex;align-items:center;gap:6px;border-radius:14px;padding:5px 11px;min-height:28px;font:${t.on ? 600 : 500} 12.5px 'Hanken Grotesk';cursor:pointer;background:${t.on ? 'rgba(var(--ink-rgb),.08)' : 'transparent'};border:1px solid ${t.on ? t.color : 'rgba(var(--ink-rgb),.16)'};color:${t.color}`)}><span aria-hidden="true" style={sx(`width:14px;border-top:2px ${t.line} ${t.color}`)} />{t.label}</button>)}
          </div>
        </div>
        <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:8px')}>
          <span style={sx('font-size:12px;color:var(--muted)')}>{LS.canSave ? '⌘↩ to save' : 'A link needs a reason.'}</span>
          <div style={sx('display:flex;gap:8px')}><button onClick={LS.cancel} style={sx(GHOST)}>Cancel</button><button className="sb-primary" onClick={LS.save} disabled={!LS.canSave} style={sx(`background:var(--accent);color:var(--on-accent);border:0;border-radius:10px;padding:10px 16px;font:600 13px 'Hanken Grotesk';cursor:pointer;opacity:${LS.canSave ? 1 : .35}`)}>{LS.ok}</button></div>
        </div>
      </div>
    </div>
  );
}

function NotePicker({ v }) {
  const { NP } = v;
  return (
    <div onClick={NP.cancel} style={sx(`position:fixed;inset:0;z-index:60;background:rgba(var(--scrim-rgb),.22);${BACK};align-items:flex-start;padding:12vh 16px 16px`)}>
      <div onClick={NP.stop} role="dialog" aria-modal="true" aria-label={NP.title} style={sx('width:100%;max-width:520px;max-height:64vh;display:flex;flex-direction:column;box-sizing:border-box;background:rgba(var(--paper-rgb),.95);backdrop-filter:blur(28px);-webkit-backdrop-filter:blur(28px);border:1px solid rgba(var(--glass),.8);box-shadow:0 30px 80px rgba(var(--shadow-rgb-2),.28);border-radius:16px;overflow:hidden;animation:rise .18s ease both')}>
        <div style={sx('padding:16px 18px 10px;display:flex;flex-direction:column;gap:10px;border-bottom:1px solid rgba(var(--ink-rgb),.07)')}>
          <span style={sx("font:500 19px/1.2 'Newsreader'")}>{NP.title}</span>
          <input autoFocus value={NP.q} onChange={NP.onQ} onKeyDown={NP.onKey} role="combobox" aria-expanded="true" aria-controls="np-list" aria-activedescendant={NP.activeId} aria-label="Find a note by ID or words" placeholder="Find a note by ID or words…" style={sx('background:var(--surface);border:1px solid var(--edge);border-radius:8px;padding:9px 12px;font-size:14px')} />
        </div>
        <div id="np-list" role="listbox" aria-label="Notes" style={sx('overflow:auto;padding:6px')}>
          {NP.items.map(it => <div key={it.key} id={it.domId} role="option" aria-selected={it.on} onClick={it.pick} style={sx(`display:flex;gap:10px;align-items:baseline;padding:8px 10px;border-radius:8px;cursor:pointer;background:${it.on ? 'rgba(var(--ink-rgb),.07)' : 'transparent'}`)}><span style={sx("flex:none;min-width:34px;font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--accent)")}>{it.id || '+'}</span><span style={sx('flex:1;font-size:13.5px')}>{it.title}</span>{it.after && <span style={sx("flex:none;font:600 11px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted)")}>{it.after}</span>}</div>)}
        </div>
      </div>
    </div>
  );
}

const ICON_BTN = "display:flex;align-items:center;gap:6px;background:transparent;border:1px solid rgba(var(--ink-rgb),.14);border-radius:8px;padding:5px 10px;min-height:30px;font:500 12.5px 'Hanken Grotesk';color:var(--ink-3);cursor:pointer";
function ImportSheet({ v }) {
  const { IM } = v, R = IM.rw;
  return (
    <div onClick={IM.close} style={sx(`position:fixed;inset:0;z-index:58;background:rgba(var(--scrim-rgb),.22);${BACK};align-items:flex-start;padding:38px 16px 16px`)}>
      <div onClick={IM.stop} role="dialog" aria-modal="true" aria-labelledby="imp-title" onDragOver={IM.onDragOver} onDragLeave={IM.onDragLeave} onDrop={IM.onDrop} style={sx('width:100%;max-width:840px;height:min(640px,84vh);display:grid;grid-template-rows:auto minmax(0,1fr) auto;background:rgba(var(--paper-rgb),.96);backdrop-filter:blur(28px);-webkit-backdrop-filter:blur(28px);border:1px solid rgba(var(--glass),.8);border-top:0;box-shadow:0 30px 80px rgba(var(--shadow-rgb-2),.28);border-radius:0 0 16px 16px;overflow:hidden;animation:sheet .22s cubic-bezier(.2,.8,.2,1) both')}>
        <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;padding:14px 18px;border-bottom:1px solid rgba(var(--ink-rgb),.08)')}>
          <span id="imp-title" style={sx("font:600 15px 'Hanken Grotesk'")}>Import highlights</span>
          <div style={sx('display:flex;gap:6px')}>
            <button onClick={IM.chooseFile} style={sx(ICON_BTN)} title="My Clippings.txt from a Kindle, the Kindle app's exported notebook, or a PDF"><Icon n="file" s={14} />Kindle or PDF…</button>
            {R.can && <button onClick={R.open} style={sx(ICON_BTN)} title={R.has ? 'Fetch your Readwise highlights' : 'Connect Readwise'}><Icon n="book" s={14} />{R.has ? 'Readwise' : 'Readwise…'}</button>}
            <input ref={IM.fileRef} type="file" accept=".txt,.html,.htm,.pdf" multiple onChange={IM.onFile} aria-label="Choose a highlights file" style={sx('display:none')} />
          </div>
        </div>
        <div style={sx('display:grid;grid-template-columns:270px minmax(0,1fr);min-height:0')}>
          <div style={sx('display:flex;flex-direction:column;gap:6px;padding:12px;border-right:1px solid rgba(var(--ink-rgb),.08);min-height:0;overflow:auto')}>
            <div role="listbox" aria-label="Books" style={sx('display:flex;flex-direction:column;gap:6px')}>
              {IM.books.map(b => <div key={b.key} role="option" aria-selected={b.on} tabIndex={0} onClick={b.pick} onKeyDown={e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); b.pick(); } }} style={sx(`display:flex;gap:10px;align-items:center;padding:9px 10px;border-radius:10px;cursor:pointer;border:1.5px solid ${b.on ? 'var(--accent)' : 'transparent'};background:${b.on ? 'rgba(var(--paper-rgb),.95)' : 'transparent'}`)}>
                <span aria-hidden="true" style={sx(`flex:none;width:22px;height:30px;border-radius:3px;background:${b.tint}`)} />
                <span style={sx('flex:1;min-width:0;display:flex;flex-direction:column')}><span style={sx("font:500 15px/1.25 'Newsreader';overflow:hidden;text-overflow:ellipsis;white-space:nowrap")}>{b.title}</span><span style={sx('font-size:11.5px;color:var(--muted)')}>{b.meta}</span></span>
                <span style={sx(`flex:none;font:600 11px 'Hanken Grotesk';padding:2px 8px;border-radius:10px;background:${b.fresh ? 'var(--accent)' : 'rgba(var(--ink-rgb),.08)'};color:${b.fresh ? 'var(--on-accent)' : 'var(--ink-4)'}`)}>{b.freshText}</span>
              </div>)}
            </div>
            <div aria-hidden="true" style={sx(`margin-top:auto;padding:18px 12px;border-radius:12px;border:1.5px dashed ${IM.drop ? 'var(--accent)' : 'rgba(var(--ink-rgb),.22)'};background:${IM.drop ? 'rgba(var(--accent-rgb),.07)' : 'transparent'};text-align:center;font-size:12.5px;line-height:1.45;color:var(--ink-4)`)}>Drop My Clippings.txt<br />or a PDF here</div>
          </div>
          <div style={sx('min-height:0;overflow:auto;padding:16px 20px;display:flex;flex-direction:column;gap:6px')}>
            {R.form && <div role="group" aria-label="Connect Readwise" style={sx('display:flex;flex-direction:column;gap:8px;padding:12px 14px;border-radius:12px;background:rgba(var(--blue-rgb),.07);margin-bottom:8px')}>
              <span style={sx('font-size:13px;line-height:1.45;color:var(--ink-3)')}>Paste your access token from readwise.io/access_token. It's kept in your Mac's keychain and only sent to Readwise.</span>
              <div style={sx('display:flex;gap:8px')}><input autoFocus type="password" value={R.token} onChange={R.onToken} onKeyDown={e => { if (e.key === 'Enter') R.save(); }} aria-label="Readwise access token" placeholder="Access token" style={sx('flex:1;background:var(--surface);border:1px solid var(--rule);border-radius:8px;padding:8px 10px;font-size:13px')} /><button onClick={R.cancel} style={sx(GHOST)}>Cancel</button><button className="sb-primary" onClick={R.save} style={sx("background:var(--accent);color:var(--on-accent);border:0;border-radius:10px;padding:8px 14px;font:600 13px 'Hanken Grotesk';cursor:pointer")}>Connect</button></div>
            </div>}
            {IM.busy && <span role="status" style={sx('font-size:13px;color:var(--ink-4)')}>{IM.busy}</span>}
            {IM.err && <span role="alert" style={sx('font-size:13px;color:var(--accent)')}>{IM.err}</span>}
            {!IM.hasBooks && !IM.busy && <div style={sx("margin:auto;max-width:380px;text-align:center;font:italic 400 17px/1.5 'Newsreader';color:var(--ink-4)")}>Choose a Kindle clippings file, the Kindle app's exported notebook or a PDF with highlights, or connect Readwise. Kindle has no public API, so its file is the way in.</div>}
            {IM.cur && <>
              <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;margin-bottom:6px')}>
                <span style={sx("font:600 19px/1.25 'Newsreader'")}>{IM.cur.title} · {IM.cur.fresh ? `${IM.cur.fresh} new` : 'nothing new'}</span>
                <div role="radiogroup" aria-label="Show" style={sx('display:flex;gap:2px;padding:3px;border-radius:9px;background:rgba(var(--ink-rgb),.06)')}>{IM.show.map(m => <button key={m.key} role="radio" aria-checked={m.on} onClick={m.pick} style={sx(`border:0;border-radius:7px;padding:4px 11px;font:${m.on ? 600 : 500} 12.5px 'Hanken Grotesk';cursor:pointer;background:${m.on ? 'rgba(var(--paper-rgb),.95)' : 'transparent'};color:${m.on ? 'var(--ink)' : 'var(--ink-4)'}`)}>{m.label}</button>)}</div>
              </div>
              {IM.allIn && <span style={sx('font-size:13px;color:var(--muted)')}>Every highlight from this book is already in your box. Show All to see them.</span>}
              {IM.rows.map(r => <label key={r.key} style={sx(`display:grid;grid-template-columns:22px minmax(0,1fr) auto;gap:12px;align-items:start;padding:9px 4px;cursor:${r.fresh ? 'pointer' : 'default'};opacity:${r.fresh ? (r.on ? 1 : .55) : .4}`)}>
                <input type="checkbox" checked={r.on} disabled={!r.fresh} onChange={r.toggle} aria-label={r.label} style={sx('width:17px;height:17px;margin:3px 0 0;accent-color:var(--ink)')} />
                <span style={sx('display:flex;flex-direction:column;gap:3px')}><span style={sx("font:400 16px/1.4 'Newsreader'")}>{r.text}</span>{r.hasNote && <span style={sx('font-size:12.5px;color:var(--ink-4)')}>Your note: {r.note}</span>}</span>
                <span style={sx("font:600 11.5px 'Hanken Grotesk';font-variant-numeric:tabular-nums;color:var(--muted);white-space:nowrap;padding-top:4px")}>{r.page}</span>
              </label>)}
            </>}
          </div>
        </div>
        <div style={sx('display:flex;justify-content:space-between;align-items:center;gap:10px;padding:12px 18px;border-top:1px solid rgba(var(--ink-rgb),.08)')}>
          <span style={sx('font-size:12px;color:var(--muted)')}>{R.has ? <>Readwise connected · <a onClick={R.forget}>Disconnect</a> · </> : ''}One literature note per book. Highlights already in your box are skipped.</span>
          <div style={sx('display:flex;gap:8px')}><button onClick={IM.close} style={sx(GHOST)}>Cancel</button><button className="sb-primary" onClick={IM.send} disabled={!IM.canSend} style={sx(`background:var(--accent);color:var(--on-accent);border:0;border-radius:10px;padding:10px 16px;font:600 13px 'Hanken Grotesk';cursor:pointer;opacity:${IM.canSend ? 1 : .35}`)}>{IM.sendLabel}</button></div>
        </div>
      </div>
    </div>
  );
}

function Toast({ v }) {
  const { TO } = v;
  return (
    <div role="status" style={sx(`position:fixed;left:50%;bottom:${TO.bottom};transform:translateX(-50%);z-index:70;display:flex;align-items:center;gap:14px;max-width:calc(100vw - 32px);box-sizing:border-box;padding:11px 14px 11px 16px;border-radius:14px;background:rgba(var(--ink-rgb),.88);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:var(--paper);font-size:13.5px;box-shadow:0 14px 34px rgba(var(--ink-rgb),.28);animation:rise .2s ease both`)}><span>{TO.msg}</span>{TO.hasAction && <button onClick={TO.run} style={sx("background:transparent;border:0;color:var(--hl);font:600 13px 'Hanken Grotesk';cursor:pointer;white-space:nowrap;padding:0")}>{TO.label}</button>}<button onClick={TO.close} aria-label="Dismiss" style={sx('background:transparent;border:0;color:rgba(var(--paper-rgb-3),.6);cursor:pointer;font-size:14px;padding:0')}>×</button></div>
  );
}

export function Overlays({ v }) {
  return <>
    {v.cap.open && <Capture v={v} />}
    {v.pal.open && <Palette v={v} />}
    {v.SP.open && <Split v={v} />}
    {v.ST.open && <Settings v={v} />}
    {v.CF.open && <Confirm v={v} />}
    {v.LS.open && <LinkSheet v={v} />}
    {v.NP.open && <NotePicker v={v} />}
    {v.IM.open && <ImportSheet v={v} />}
    {v.TO.open && <Toast v={v} />}
  </>;
}
