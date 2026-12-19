// Style strings the design repeats across views (kept verbatim from Smart Notes v2).
export const BLOBS = [
  'position:absolute;width:680px;height:680px;left:-180px;top:-220px;border-radius:50%;background:radial-gradient(closest-side,var(--blob-1),transparent)',
  'position:absolute;width:760px;height:760px;right:-240px;top:16%;border-radius:50%;background:radial-gradient(closest-side,var(--blob-2),transparent)',
  'position:absolute;width:600px;height:600px;left:36%;bottom:-300px;border-radius:50%;background:radial-gradient(closest-side,var(--blob-3),transparent)'
];
// Frosted panels: the writing surface (paper) and the side panels (glass).
export const PAPER = 'background:rgba(var(--paper-rgb),.84);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);border:1px solid rgba(var(--glass),.78);box-shadow:inset 0 1px 0 rgba(var(--glass),.9),0 16px 44px rgba(var(--shadow-rgb),.09);border-radius:20px';
export const GLASS = 'box-sizing:border-box;background:rgba(var(--paper-rgb-2),.55);backdrop-filter:blur(24px) saturate(150%);-webkit-backdrop-filter:blur(24px) saturate(150%);border:1px solid rgba(var(--glass),.62);box-shadow:inset 0 1px 0 rgba(var(--glass),.75),0 12px 32px rgba(var(--shadow-rgb),.07);border-radius:18px';
export const LABEL = "font:600 10.5px 'Hanken Grotesk';letter-spacing:.08em;text-transform:uppercase;color:var(--muted)";
export const H_SECTION = "display:flex;justify-content:space-between;align-items:baseline;border-bottom:1px solid rgba(var(--ink-rgb),.08);padding-bottom:8px";
export const BTN_DARK = "background:var(--accent);color:var(--on-accent);border:0;cursor:pointer";
export const BTN_GHOST = "background:transparent;border:1px solid rgba(var(--ink-rgb),.16);cursor:pointer;color:var(--ink-3)";
export const DASHED_SELECT = "background:rgba(var(--glass),.6);border:1px dashed rgba(var(--ink-rgb),.25);border-radius:8px;color:var(--ink-4);cursor:pointer";
export const MODAL_BACK = 'position:fixed;inset:0;background:rgba(var(--scrim-rgb),.18);backdrop-filter:blur(3px);-webkit-backdrop-filter:blur(3px);display:flex;justify-content:center;animation:fade .15s ease both';
