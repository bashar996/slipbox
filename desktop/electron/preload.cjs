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
  reveal: () => ipcRenderer.invoke('box:reveal'),
  saveFile: (name, text, filters) => ipcRenderer.invoke('file:save', { name, text, filters }),
  onMenu: fn => { const h = (_e, cmd) => fn(cmd); ipcRenderer.on('menu', h); return () => ipcRenderer.removeListener('menu', h); }
});
