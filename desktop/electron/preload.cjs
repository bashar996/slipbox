// Narrow bridge between the page and the main process. The page never touches Node directly.
const { contextBridge, ipcRenderer } = require('electron');

contextBridge.exposeInMainWorld('slipbox', {
  platform: process.platform,
  load: () => ipcRenderer.invoke('box:load'),
  save: json => ipcRenderer.invoke('box:save', json),
  // Used only while the window is closing, when an async write might not finish.
  saveSync: json => ipcRenderer.sendSync('box:saveSync', json),
  setTheme: source => ipcRenderer.send('theme:set', source),
  reveal: () => ipcRenderer.invoke('box:reveal'),
  saveFile: (name, text, filters) => ipcRenderer.invoke('file:save', { name, text, filters }),
  onMenu: fn => { const h = (_e, cmd) => fn(cmd); ipcRenderer.on('menu', h); return () => ipcRenderer.removeListener('menu', h); }
});
