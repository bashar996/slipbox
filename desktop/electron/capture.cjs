// Capture from anywhere (D6): ⌥Space opens a floating note over whatever you're doing, a menu bar extra
// shows the inbox and a note to revisit, and files dropped on the Dock icon become slips.
// Slips go to the open window when there is one (it owns the box and its sync); otherwise straight into
// the file, which the window reads when it next opens.
const { BrowserWindow, globalShortcut, Tray, Menu, nativeImage, ipcMain, app, screen, shell } = require('electron');
const { execFile } = require('child_process');
const path = require('path');
const fs = require('fs');

const SHORTCUT = process.platform === 'darwin' ? 'Alt+Space' : 'CommandOrControl+Shift+Space';
const SHORTCUT_LABEL = process.platform === 'darwin' ? '⌥Space' : 'Ctrl+Shift+Space';
const DAY = 86400000;

// The page in front, from Safari or Chrome, via AppleScript. macOS asks once for permission
// (NSAppleEventsUsageDescription). Anything else, or no answer within a second: no page.
const SCRIPT = `
tell application "System Events" to set frontApp to name of first application process whose frontmost is true
if frontApp is "Safari" then
  tell application "Safari" to return frontApp & linefeed & (name of current tab of front window) & linefeed & (URL of current tab of front window)
else if frontApp is "Google Chrome" then
  tell application "Google Chrome" to return frontApp & linefeed & (title of active tab of front window) & linefeed & (URL of active tab of front window)
end if
return frontApp`;
function frontPage() {
  if (process.platform !== 'darwin') return Promise.resolve(null);
  return new Promise(resolve => {
    execFile('osascript', ['-e', SCRIPT], { timeout: 1200 }, (err, out) => {
      if (err) return resolve(null);
      const [appName, title, url] = String(out).trim().split('\n');
      resolve(url && /^https?:/.test(url) ? { app: appName, title: (title || '').trim(), url: url.trim() } : null);
    });
  });
}
const hostOf = url => { try { return new URL(url).hostname.replace(/^www\./, ''); } catch (e) { return ''; } };

// The slip: your words first, then where it came from (as SlipboxCore's SharedClip.slipText).
function slipText(text, page) {
  const parts = [String(text || '').trim()].filter(Boolean);
  if (page) parts.push('— ' + [page.title, page.url].filter(Boolean).join(' · '));
  return parts.join('\n');
}

// A 16pt menu bar glyph drawn in code (a slip with two lines), as a template image so macOS tints it.
function trayIcon() {
  const S = 32, buf = Buffer.alloc(S * S * 4);
  const dot = (x, y) => { const i = (y * S + x) * 4; buf[i] = 0; buf[i + 1] = 0; buf[i + 2] = 0; buf[i + 3] = 255; };
  for (let x = 4; x < 28; x++) for (const y of [6, 7, 24, 25]) dot(x, y);
  for (let y = 6; y < 26; y++) for (const x of [4, 5, 26, 27]) dot(x, y);
  for (let x = 9; x < 23; x++) { dot(x, 12); dot(x, 13); }
  for (let x = 9; x < 18; x++) { dot(x, 18); dot(x, 19); }
  const img = nativeImage.createFromBitmap(buf, { width: S, height: S, scaleFactor: 2 });
  img.setTemplateImage(true);
  return img;
}

// Inbox count and the note to revisit today: the least recently touched notes with something written,
// one a day in turn (as SlipboxCore's widgetSnapshot and revisitCard).
function statsOf(data) {
  const d = (data && data.d) || {};
  const notes = (d.notes || []).filter(n => n && !n.deleted && ((n.title || '').trim() || (n.body || '').trim()));
  const list = notes.map(n => ({ n, t: Math.max(n.visited || 0, n.edited || 0) })).sort((a, b) => a.t - b.t || (a.n.id < b.n.id ? -1 : 1)).slice(0, 7).map(x => x.n);
  const now = new Date(), day = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime() - now.getTimezoneOffset() * 60000) / DAY);
  const revisit = list.length ? list[((day % list.length) + list.length) % list.length] : null;
  return { inbox: (d.fleeting || []).length, revisit: revisit ? { id: revisit.id, title: revisit.title || '' } : null };
}

module.exports = function setupCapture({ getWin, showWin, readBox, writeBox, pageUrl, preload, bg }) {
  let panel = null, tray = null, stats = { inbox: 0, revisit: null }, ready = false;
  const pending = [];

  function addSlip(text, origin) {
    const t = String(text || '').trim(); if (!t) return null;
    const slip = { id: 'f' + Date.now(), text: t, origin: origin || 'Desktop', ts: Date.now() };
    const win = getWin();
    if (win && !win.webContents.isLoading()) win.webContents.send('slip:add', slip);
    else {
      const r = readBox(); const data = (r.ok && r.data) || { app: 'slipbox', version: 2, d: { notes: [], fleeting: [], sources: [], lit: [], index: [], projects: [] } };
      data.d = data.d || {}; data.d.fleeting = [slip].concat(data.d.fleeting || []);
      writeBox(JSON.stringify(data));
    }
    return slip;
  }

  function makePanel() {
    const mac = process.platform === 'darwin';
    panel = new BrowserWindow({
      width: 640, height: 190, show: false, frame: false, resizable: false, movable: true, minimizable: false, maximizable: false, fullscreenable: false,
      alwaysOnTop: true, skipTaskbar: true, title: 'Fleeting note', transparent: mac, backgroundColor: mac ? '#00000000' : bg(),
      ...(mac ? { type: 'panel', vibrancy: 'hud', visualEffectState: 'active', roundedCorners: true } : {}),
      webPreferences: { preload, contextIsolation: true, nodeIntegration: false, sandbox: true, spellcheck: true }
    });
    panel.setVisibleOnAllWorkspaces(true, { visibleOnFullScreen: true });
    panel.loadURL(pageUrl('#capture'));
    panel.on('blur', () => { if (panel && panel.isVisible() && !process.env.SLIPBOX_TEST) panel.hide(); });
    panel.on('closed', () => { panel = null; });
  }

  async function openCapture(prefill) {
    const page = prefill && prefill.page !== undefined ? prefill.page : await frontPage();
    if (!panel) makePanel();
    const { workArea } = screen.getDisplayNearestPoint(screen.getCursorScreenPoint());
    const [w] = panel.getSize();
    panel.setPosition(Math.round(workArea.x + (workArea.width - w) / 2), Math.round(workArea.y + workArea.height * 0.26));
    const send = () => panel.webContents.send('capture:open', { page: page ? { ...page, host: hostOf(page.url) } : null, text: (prefill && prefill.text) || '', shortcut: SHORTCUT_LABEL });
    if (panel.webContents.isLoading()) panel.webContents.once('did-finish-load', send); else send();
    panel.show(); panel.focus();
  }

  ipcMain.handle('capture:save', (_e, { text, page }) => {
    const slip = addSlip(slipText(text, page), 'Desktop');
    if (panel) panel.hide();
    return { ok: !!slip, inbox: stats.inbox + (slip ? 1 : 0) };
  });
  ipcMain.on('capture:close', () => { if (panel) panel.hide(); });

  function buildTray() {
    if (!tray) return;
    const send = cmd => () => { showWin(); const w = getWin(); const go = () => w.webContents.send('menu', cmd); if (w.webContents.isLoading()) w.webContents.once('did-finish-load', () => setTimeout(go, 400)); else go(); };
    const items = [
      { label: 'New Fleeting Note', accelerator: SHORTCUT, registerAccelerator: false, click: () => openCapture() },
      stats.revisit ? { label: `Revisit a Note: ${stats.revisit.id}`, sublabel: stats.revisit.title.slice(0, 60), toolTip: stats.revisit.title, click: send('open:' + stats.revisit.id) } : { label: 'Revisit a Note', enabled: false },
      { label: `Inbox · ${stats.inbox}`, click: send('inbox') },
      { type: 'separator' },
      { label: 'Open Slipbox', click: () => showWin() },
      { label: 'Quit Slipbox', role: 'quit' }
    ];
    tray.setContextMenu(Menu.buildFromTemplate(items));
    tray.setToolTip(`Slipbox · ${stats.inbox} in the inbox`);
    global.__slipboxTray = items.map(i => i.label || '—');
  }
  function noteSaved(json) { try { stats = statsOf(JSON.parse(json)); buildTray(); } catch (e) { /* not JSON */ } }

  // Files dropped on the Dock icon (or opened with Slipbox): text becomes a slip, a link becomes a slip
  // with its address, a PDF goes to Import Highlights.
  function openFile(file) {
    if (!ready) { pending.push(file); return; }
    const ext = path.extname(file).toLowerCase(), name = path.basename(file);
    let text = '';
    try {
      if (ext === '.pdf') { const w = getWin(); showWin(); const data = fs.readFileSync(file); const go = () => getWin().webContents.send('import:file', { name, data }); if (w && !w.webContents.isLoading()) go(); else getWin().webContents.once('did-finish-load', () => setTimeout(go, 600)); return; }
      const raw = fs.readFileSync(file, 'utf8');
      if (ext === '.webloc') { const m = raw.match(/<string>([^<]+)<\/string>/); text = m ? '— ' + m[1].trim() : ''; }
      else if (ext === '.url') { const m = raw.match(/^URL=(.+)$/m); text = m ? '— ' + m[1].trim() : ''; }
      else text = raw.trim().slice(0, 4000) + '\n— ' + name;
    } catch (e) { return; }
    if (addSlip(text, 'Desktop')) {
      const w = getWin(); if (w) w.webContents.send('menu', 'toast:Saved to inbox from the Dock.');
    }
  }
  app.on('open-file', (e, file) => { e.preventDefault(); openFile(file); });

  function start() {
    ready = true;
    try { globalShortcut.register(SHORTCUT, () => openCapture()); } catch (e) { /* taken by another app */ }
    try { tray = new Tray(trayIcon()); tray.on('click', () => { if (process.platform !== 'darwin') tray.popUpContextMenu(); }); } catch (e) { tray = null; }
    const r = readBox(); if (r.ok && r.data) stats = statsOf(r.data);
    buildTray();
    pending.splice(0).forEach(openFile);
    app.on('will-quit', () => globalShortcut.unregisterAll());
    // For the end-to-end tests: open the panel or drop a file without a keyboard or a Dock.
    global.__slipboxCapture = openCapture; global.__slipboxOpenFile = openFile;
  }
  return { start, noteSaved, openCapture, shortcutLabel: SHORTCUT_LABEL };
};
module.exports.slipText = slipText;
module.exports.statsOf = statsOf;
