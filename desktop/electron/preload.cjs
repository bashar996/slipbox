// Narrow bridge between the page and the main process. The page never touches Node directly.
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('slipbox', {
  platform: process.platform,
  firebaseEmulator: (process.argv.find(a => a.startsWith('--slipbox-emulator=')) || '').split('=')[1] || '',
  listenEmailLink: port => ipcRenderer.invoke('auth:listen-email-link', port),
  stopEmailLink: () => ipcRenderer.invoke('auth:stop-email-link'),
  onEmailLink: fn => { const h = (_e, url) => fn(url); ipcRenderer.on('auth:email-link', h); return () => ipcRenderer.removeListener('auth:email-link', h); },
  googleSignIn: (clientId, clientSecret) => ipcRenderer.invoke('auth:google', clientId, clientSecret),
  snapshotBox: json => ipcRenderer.invoke('box:snapshot', json),
  load: () => ipcRenderer.invoke('box:load'),
  save: json => ipcRenderer.invoke('box:save', json),
  // Used only while the window is closing, when an async write might not finish.
  saveSync: json => ipcRenderer.sendSync('box:saveSync', json),
  setTheme: source => ipcRenderer.send('theme:set', source),
  setFormatMenu: on => ipcRenderer.send('menu:format', !!on),
  popupMenu: items => ipcRenderer.invoke('menu:popup', items),
  onSlip: fn => { const h = (_e, slip) => fn(slip); ipcRenderer.on('slip:add', h); return () => ipcRenderer.removeListener('slip:add', h); },
  onImportFile: fn => { const h = (_e, file) => fn(file); ipcRenderer.on('import:file', h); return () => ipcRenderer.removeListener('import:file', h); },
  onCaptureOpen: fn => { const h = (_e, ctx) => fn(ctx); ipcRenderer.on('capture:open', h); return () => ipcRenderer.removeListener('capture:open', h); },
  captureSave: (text, page) => ipcRenderer.invoke('capture:save', { text, page }),
  captureClose: () => ipcRenderer.send('capture:close'),
  readwise: { has: () => ipcRenderer.invoke('readwise:has'), save: t => ipcRenderer.invoke('readwise:save', t), forget: () => ipcRenderer.invoke('readwise:forget'), fetch: () => ipcRenderer.invoke('readwise:fetch') },
  reveal: () => ipcRenderer.invoke('box:reveal'),
  saveFile: (name, text, filters) => ipcRenderer.invoke('file:save', { name, text, filters }),
  onMenu: fn => { const h = (_e, cmd) => fn(cmd); ipcRenderer.on('menu', h); return () => ipcRenderer.removeListener('menu', h); }
});
