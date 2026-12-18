// Slipbox desktop: main process. Owns the window, the menu and the slip-box file on disk.
const { app, BrowserWindow, ipcMain, dialog, Menu, shell, nativeTheme, safeStorage } = require('electron');
const path = require('path');
const fs = require('fs');
const os = require('os');
const auth = require('./auth.cjs');
const setupCapture = require('./capture.cjs');

const DEV_URL = process.env.VITE_DEV_SERVER_URL;
// SLIPBOX_DATA_DIR lets tests (or a second profile) point at another folder.
if (process.env.SLIPBOX_DATA_DIR) app.setPath('userData', path.resolve(process.env.SLIPBOX_DATA_DIR));

const dataDir = () => app.getPath('userData');
const dataFile = () => path.join(dataDir(), 'slipbox.json');

// --- storage -------------------------------------------------------------
// One JSON file. Writes go to a temp file first and are renamed into place, so a crash
// mid-write can never leave a half-written slip-box. The previous good copy is kept as .bak.
function readBox() {
  const file = dataFile();
  let raw;
  try { raw = fs.readFileSync(file, 'utf8'); } catch (e) {
    if (e.code === 'ENOENT') return { ok: true, data: null, firstRun: true };
    return { ok: false, error: `Couldn't read your slip-box: ${e.message}` };
  }
  try { return { ok: true, data: JSON.parse(raw) }; } catch (e) {
    // Corrupt file: move it aside (never delete), then try the backup.
    const aside = path.join(dataDir(), `slipbox.corrupt-${Date.now()}.json`);
    try { fs.renameSync(file, aside); } catch (er) {}
    try {
      const bakRaw = fs.readFileSync(file + '.bak', 'utf8'), bak = JSON.parse(bakRaw);
      try { fs.writeFileSync(file, bakRaw, 'utf8'); } catch (er) {} // so the next launch opens the restored box too
      return { ok: true, data: bak, recovered: `Your slip-box file was damaged, so the last backup was restored. The damaged copy was kept as ${path.basename(aside)}.` };
    } catch (er) {
      return { ok: true, data: null, recovered: `Your slip-box file was damaged and no backup was found. The damaged copy was kept as ${path.basename(aside)}.` };
    }
  }
}

let lastWritten = null;
let capture = null;
function writeBox(json) {
  if (typeof json !== 'string' || json === lastWritten) return { ok: true };
  const file = dataFile(), tmp = file + '.tmp';
  try {
    fs.mkdirSync(dataDir(), { recursive: true });
    fs.writeFileSync(tmp, json, 'utf8');
    if (fs.existsSync(file)) { try { fs.copyFileSync(file, file + '.bak'); } catch (e) {} }
    fs.renameSync(tmp, file);
    lastWritten = json;
    if (capture) capture.noteSaved(json);
    return { ok: true };
  } catch (e) {
    return { ok: false, error: e.message };
  }
}

ipcMain.handle('box:load', () => Object.assign(readBox(), { userName: defaultName(), platform: process.platform, dataPath: dataFile() }));
ipcMain.handle('box:save', (_e, json) => writeBox(json));
ipcMain.on('box:saveSync', (e, json) => { e.returnValue = writeBox(json); });
ipcMain.handle('box:reveal', () => { shell.showItemInFolder(dataFile()); return true; });
// Before the first sync merges this computer's box with the cloud's, keep a copy of it as it was.
ipcMain.handle('box:snapshot', (_e, json) => {
  try { const f = path.join(dataDir(), `slipbox.before-sync-${new Date().toISOString().slice(0, 10)}.json`); if (!fs.existsSync(f)) fs.writeFileSync(f, json, 'utf8'); return { ok: true }; }
  catch (e) { return { ok: false, error: e.message }; }
});

// The Format menu works only while a note's text has focus (HIG: unavailable commands are dimmed).
ipcMain.on('menu:format', (_e, on) => {
  const m = Menu.getApplicationMenu(); if (!m) return;
  for (const id of ['bold', 'italic', 'highlight', 'strike', 'code', 'heading', 'bullet', 'task', 'quote', 'link']) { const it = m.getMenuItemById('fmt:' + id); if (it) it.enabled = !!on; }
});

// A native context menu for the page (right-click on a note, a slip, a link). The page sends plain
// items and gets back the id of the one picked, or null. Native menus read out in VoiceOver and
// open from the keyboard with Shift-F10 or the context-menu key.
ipcMain.handle('menu:popup', (e, items) => new Promise(resolve => {
  let picked = null;
  const build = list => (list || []).map(it => it.separator ? { type: 'separator' } : {
    label: String(it.label || ''), enabled: it.enabled !== false, type: it.checked != null ? 'checkbox' : 'normal', checked: !!it.checked,
    submenu: it.submenu ? build(it.submenu) : undefined,
    click: it.submenu ? undefined : () => { picked = it.id; }
  });
  const menu = Menu.buildFromTemplate(build(items));
  menu.popup({ window: BrowserWindow.fromWebContents(e.sender), callback: () => setImmediate(() => resolve(picked)) });
}));

// Readwise (D7): the token is kept encrypted with the system keychain (safeStorage) and used only here,
// so the page never holds it. The page gets the export's JSON pages back.
const rwFile = () => path.join(dataDir(), 'readwise.token');
ipcMain.handle('readwise:has', () => fs.existsSync(rwFile()));
ipcMain.handle('readwise:forget', () => { try { fs.unlinkSync(rwFile()); } catch (e) {} return true; });
ipcMain.handle('readwise:save', async (_e, token) => {
  const t = String(token || '').trim(); if (!t) return { ok: false, error: 'Paste your Readwise access token.' };
  if (!safeStorage.isEncryptionAvailable()) return { ok: false, error: "This computer can't store the token safely." };
  try { const r = await fetch('https://readwise.io/api/v2/auth/', { headers: { Authorization: `Token ${t}` } }); if (r.status !== 204) return { ok: false, error: "Readwise didn't accept that token." }; }
  catch (e) { return { ok: false, error: "Couldn't reach Readwise. Check your connection." }; }
  fs.mkdirSync(dataDir(), { recursive: true }); fs.writeFileSync(rwFile(), safeStorage.encryptString(t), { mode: 0o600 });
  return { ok: true };
});
ipcMain.handle('readwise:fetch', async () => {
  let token; try { token = safeStorage.decryptString(fs.readFileSync(rwFile())); } catch (e) { return { ok: false, error: 'Connect Readwise first.' }; }
  const pages = []; let cursor = null;
  try {
    for (let i = 0; i < 50; i++) {
      const url = 'https://readwise.io/api/v2/export/' + (cursor ? `?pageCursor=${encodeURIComponent(cursor)}` : '');
      const r = await fetch(url, { headers: { Authorization: `Token ${token}` } });
      if (r.status === 429) { await new Promise(res => setTimeout(res, 1000 * (+r.headers.get('retry-after') || 3))); i--; continue; }
      if (!r.ok) return { ok: false, error: `Readwise answered ${r.status}.` };
      const page = await r.json(); pages.push(page); cursor = page.nextPageCursor; if (!cursor) break;
    }
  } catch (e) { return { ok: false, error: "Couldn't reach Readwise. Check your connection." }; }
  return { ok: true, pages };
});

ipcMain.handle('file:save', async (e, { name, text, filters }) => {
  const win = BrowserWindow.fromWebContents(e.sender);
  const res = await dialog.showSaveDialog(win, { defaultPath: path.join(app.getPath('documents'), name), filters: filters || [] });
  if (res.canceled || !res.filePath) return { ok: false, canceled: true };
  try { fs.writeFileSync(res.filePath, text, 'utf8'); return { ok: true, path: res.filePath }; } catch (err) { return { ok: false, error: err.message }; }
});

// --- theme ---------------------------------------------------------------
// The page owns the setting ('system' | 'light' | 'dark'); main mirrors it into nativeTheme so menus,
// dialogs and form controls match, and remembers it so the next window opens on the right background.
const themeFile = () => path.join(dataDir(), 'theme.json');
const BG = { light: '#EDE8DE', dark: '#151412' };
function loadThemeSource() {
  try { const t = JSON.parse(fs.readFileSync(themeFile(), 'utf8')).source; if (['system', 'light', 'dark'].includes(t)) nativeTheme.themeSource = t; } catch (e) {}
}
ipcMain.on('theme:set', (e, source) => {
  if (!['system', 'light', 'dark'].includes(source)) return;
  nativeTheme.themeSource = source;
  try { fs.mkdirSync(dataDir(), { recursive: true }); fs.writeFileSync(themeFile(), JSON.stringify({ source })); } catch (er) {}
  const w = BrowserWindow.fromWebContents(e.sender);
  if (w) w.setBackgroundColor(nativeTheme.shouldUseDarkColors ? BG.dark : BG.light);
});

function defaultName() {
  let n = '';
  try { n = os.userInfo().username || ''; } catch (e) {}
  n = n.split(/[._\-\s]/)[0] || 'there';
  return n.charAt(0).toUpperCase() + n.slice(1);
}

// --- window --------------------------------------------------------------
const pageUrl = hash => (DEV_URL || require('url').pathToFileURL(path.join(__dirname, '..', 'dist', 'index.html')).href) + hash;
function showWin() { if (!win) createWindow(); else { if (win.isMinimized()) win.restore(); win.show(); win.focus(); } }
let win = null;
function createWindow() {
  win = new BrowserWindow({
    width: 1440, height: 920, minWidth: 380, minHeight: 520,
    backgroundColor: nativeTheme.shouldUseDarkColors ? BG.dark : BG.light, title: 'Slipbox', show: false,
    // macOS: no title bar; the traffic lights float over the app's own background (see the 38px strip in Shell).
    ...(process.platform === 'darwin' ? { titleBarStyle: 'hidden', trafficLightPosition: { x: 16, y: 13 } } : {}),
    icon: path.join(__dirname, '..', 'build', 'icon.png'),
    webPreferences: { preload: path.join(__dirname, 'preload.cjs'), contextIsolation: true, nodeIntegration: false, sandbox: true, spellcheck: true,
      // Test runs point sync at the local Firebase emulators.
      additionalArguments: process.env.SLIPBOX_FIREBASE_EMULATOR ? [`--slipbox-emulator=${process.env.SLIPBOX_FIREBASE_EMULATOR}`] : [] }
  });
  win.once('ready-to-show', () => win.show());
  // Never open other pages inside the app; send real links to the browser.
  win.webContents.setWindowOpenHandler(({ url }) => { if (/^https?:/.test(url)) shell.openExternal(url); return { action: 'deny' }; });
  win.webContents.on('will-navigate', (ev, url) => { if (url !== win.webContents.getURL()) ev.preventDefault(); });
  win.loadURL(pageUrl(''));
  // The hidden ⌥Space panel is a window too; outside macOS closing the main window still quits.
  win.on('closed', () => { win = null; if (process.platform !== 'darwin') app.quit(); });
}

function buildMenu() {
  const mac = process.platform === 'darwin';
  const send = cmd => () => { if (win) win.webContents.send('menu', cmd); };
  const template = [
    ...(mac ? [{ role: 'appMenu' }] : []),
    { label: 'File', submenu: [
      { label: 'New Fleeting Note', accelerator: 'CmdOrCtrl+N', click: send('capture') },
      { label: 'Quick Capture Anywhere', accelerator: process.platform === 'darwin' ? 'Alt+Space' : 'CmdOrCtrl+Shift+Space', registerAccelerator: false, click: () => capture && capture.openCapture() },
      { label: 'Search or Jump to ID…', accelerator: 'CmdOrCtrl+K', registerAccelerator: false, click: send('search') }, // the page handles ⌘K itself, everywhere
      { type: 'separator' },
      { label: 'Import Highlights…', accelerator: 'CmdOrCtrl+Shift+I', click: send('importHighlights') },
      { label: 'Download a Backup…', accelerator: 'CmdOrCtrl+Shift+S', click: send('backup') },
      { label: 'Export as Markdown…', click: send('exportMd') },
      { label: 'Show Data File', click: () => shell.showItemInFolder(dataFile()) },
      { type: 'separator' },
      { label: 'Settings…', accelerator: 'CmdOrCtrl+,', click: send('settings') },
      ...(mac ? [] : [{ type: 'separator' }, { role: 'quit' }])
    ] },
    { role: 'editMenu' },
    // Formatting in a note's text (D1). Same Markdown as the iPhone; the page applies it to the open editor.
    { label: 'Format', submenu: [
      { label: 'Bold', accelerator: 'CmdOrCtrl+B', click: send('fmt:bold'), id: 'fmt:bold', enabled: false },
      { label: 'Italic', accelerator: 'CmdOrCtrl+I', click: send('fmt:italic'), id: 'fmt:italic', enabled: false },
      { label: 'Highlight', accelerator: 'CmdOrCtrl+Shift+H', click: send('fmt:highlight'), id: 'fmt:highlight', enabled: false },
      { label: 'Strikethrough', accelerator: 'CmdOrCtrl+Shift+X', click: send('fmt:strike'), id: 'fmt:strike', enabled: false },
      { label: 'Code', accelerator: 'CmdOrCtrl+E', click: send('fmt:code'), id: 'fmt:code', enabled: false },
      { type: 'separator' },
      { label: 'Heading', accelerator: 'CmdOrCtrl+Alt+1', click: send('fmt:heading'), id: 'fmt:heading', enabled: false },
      { label: 'Bulleted List', accelerator: 'CmdOrCtrl+Shift+7', click: send('fmt:bullet'), id: 'fmt:bullet', enabled: false },
      { label: 'Checklist', accelerator: 'CmdOrCtrl+Shift+L', click: send('fmt:task'), id: 'fmt:task', enabled: false },
      { label: 'Quote', accelerator: "CmdOrCtrl+'", click: send('fmt:quote'), id: 'fmt:quote', enabled: false },
      { type: 'separator' },
      { label: 'Link to a Note…', accelerator: 'CmdOrCtrl+L', click: send('fmt:link'), id: 'fmt:link', enabled: false }
    ] },
    { label: 'View', submenu: [
      { label: 'Toggle Sidebar', accelerator: 'CmdOrCtrl+\\', click: send('sidebar') },
      { label: 'Toggle Focus Mode', accelerator: 'CmdOrCtrl+Shift+F', click: send('focus') },
      { type: 'separator' },
      { role: 'resetZoom' }, { role: 'zoomIn' }, { role: 'zoomOut' },
      { type: 'separator' },
      { role: 'togglefullscreen' },
      ...(DEV_URL || !app.isPackaged ? [{ type: 'separator' }, { role: 'reload' }, { role: 'toggleDevTools' }] : [])
    ] },
    { role: 'windowMenu' }
  ];
  Menu.setApplicationMenu(Menu.buildFromTemplate(template));
}

// One running copy only: two windows writing the same file would overwrite each other.
if (!app.requestSingleInstanceLock()) {
  app.quit();
} else {
  app.on('second-instance', () => { if (win) { if (win.isMinimized()) win.restore(); win.focus(); } });
  app.whenReady().then(() => {
    if (process.platform === 'darwin' && !app.isPackaged && app.dock) app.dock.setIcon(path.join(__dirname, '..', 'build', 'icon.png'));
    loadThemeSource();
    auth.setup(() => win);
    buildMenu();
    createWindow();
    capture = setupCapture({ getWin: () => win, showWin, readBox, writeBox, pageUrl, preload: path.join(__dirname, 'preload.cjs'), bg: () => (nativeTheme.shouldUseDarkColors ? BG.dark : BG.light) });
    capture.start();
    app.on('activate', () => { if (!win) createWindow(); });
  });
  app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });
}
