// Sign-in plumbing that has to live outside the page: both use a tiny web server on this computer only.
//  - Email link: the link in the sign-in email opens http://localhost:<port>/email-link; we pass it to the page.
//  - Google: Google doesn't allow sign-in inside apps, so we open the system browser and receive the result on a
//    loopback address (OAuth for installed apps, with PKCE), then exchange the code for an ID token.
const http = require('http');
const crypto = require('crypto');
const { ipcMain, shell } = require('electron');

const page = (title, body) => `<!doctype html><meta charset="utf-8"><title>${title}</title>
<body style="margin:0;min-height:100vh;display:grid;place-items:center;background:#EDE8DE;color:#1F1D1A;font:15px/1.5 system-ui,sans-serif">
<div style="max-width:420px;padding:32px;text-align:center"><div style="font:600 13px system-ui;letter-spacing:.08em;text-transform:uppercase;color:#6B665D">Slipbox</div>
<h1 style="font:500 26px/1.2 Georgia,serif;margin:10px 0">${title}</h1><p style="color:#4A463F">${body}</p></div></body>`;

// Listens on both loopback addresses, since browsers may resolve localhost to either.
// IPv4 first (port 0 picks a free port), then IPv6 on the same port if this computer has it.
function bind(handler, port, host) {
  return new Promise((resolve, reject) => {
    const s = http.createServer(handler);
    s.once('error', reject);
    s.listen(port, host, () => resolve(s));
  });
}
async function listenLoopback(port, handler) {
  const v4 = await bind(handler, port, '127.0.0.1');
  const servers = [v4], actual = v4.address().port;
  try { servers.push(await bind(handler, actual, '::1')); } catch (e) {}
  return { servers, port: actual };
}
const closeAll = servers => servers.forEach(s => { try { s.close(); } catch (e) {} });

function setup(getWin) {
  // --- email link ---------------------------------------------------------
  let emailServers = null;
  ipcMain.handle('auth:listen-email-link', async (_e, port) => {
    if (emailServers) return { ok: true };
    try {
      const { servers } = await listenLoopback(port, (req, res) => {
        if (!req.url.startsWith('/email-link')) { res.writeHead(404); return res.end(); }
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
        res.end(page('You\'re signing in', 'Go back to Slipbox. You can close this tab.'));
        const w = getWin();
        if (w) { w.webContents.send('auth:email-link', `http://localhost:${port}${req.url}`); if (w.isMinimized()) w.restore(); w.focus(); }
      });
      emailServers = servers;
      return { ok: true };
    } catch (e) {
      return { ok: false, error: e.code === 'EADDRINUSE' ? `Something else on this computer is using port ${port}, so the email link can't reach Slipbox. Paste the link instead.` : e.message };
    }
  });
  ipcMain.handle('auth:stop-email-link', () => { if (emailServers) closeAll(emailServers); emailServers = null; return true; });

  // --- Google ---------------------------------------------------------------
  // Endpoints and the browser step can be replaced by the test harness (emulator runs only).
  const testing = !!process.env.SLIPBOX_FIREBASE_EMULATOR;
  const AUTH_URL = (testing && process.env.SLIPBOX_OAUTH_AUTH_URL) || 'https://accounts.google.com/o/oauth2/v2/auth';
  const TOKEN_URL = (testing && process.env.SLIPBOX_OAUTH_TOKEN_URL) || 'https://oauth2.googleapis.com/token';
  const openBrowser = testing && process.env.SLIPBOX_OAUTH_FETCH ? url => fetch(url, { redirect: 'follow' }).catch(() => {}) : url => shell.openExternal(url);

  let googleBusy = null;
  ipcMain.handle('auth:google', async (_e, clientId, clientSecret) => {
    if (!clientId) return { ok: false, error: 'Google sign-in isn\'t set up in this build yet (FIREBASE.md, step 5).' };
    if (googleBusy) closeAll(googleBusy);   // a second click restarts the flow
    const verifier = crypto.randomBytes(32).toString('base64url');
    const challenge = crypto.createHash('sha256').update(verifier).digest('base64url');
    const state = crypto.randomBytes(16).toString('base64url');
    let finish;
    const result = new Promise(r => { finish = r; });
    let servers, port;
    try {
      ({ servers, port } = await listenLoopback(0, (req, res) => {
        const u = new URL(req.url, 'http://127.0.0.1');
        if (u.pathname !== '/') { res.writeHead(404); return res.end(); }
        const ok = u.searchParams.get('state') === state && u.searchParams.get('code');
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
        res.end(ok ? page('You\'re signed in', 'Go back to Slipbox. You can close this tab.') : page('Sign-in didn\'t finish', 'Go back to Slipbox and try again.'));
        finish(ok ? { code: u.searchParams.get('code') } : { error: u.searchParams.get('error') || 'cancelled' });
      }));
    } catch (e) { return { ok: false, error: e.message }; }
    googleBusy = servers;
    const redirect = `http://127.0.0.1:${port}`;
    const q = new URLSearchParams({ client_id: clientId, redirect_uri: redirect, response_type: 'code', scope: 'openid email profile',
      code_challenge: challenge, code_challenge_method: 'S256', state, prompt: 'select_account' });
    openBrowser(`${AUTH_URL}?${q}`);
    const timeout = setTimeout(() => finish({ error: 'timeout' }), 5 * 60 * 1000);
    const got = await result;
    clearTimeout(timeout); closeAll(servers); if (googleBusy === servers) googleBusy = null;
    if (got.error) return { ok: false, error: got.error === 'access_denied' || got.error === 'cancelled' ? 'Google sign-in was cancelled.' : got.error === 'timeout' ? 'Google sign-in took too long. Try again.' : `Google sign-in failed (${got.error}).` };
    try {
      const r = await fetch(TOKEN_URL, { method: 'POST', headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({ code: got.code, client_id: clientId, client_secret: clientSecret || '', redirect_uri: redirect, grant_type: 'authorization_code', code_verifier: verifier }) });
      const j = await r.json();
      if (!j.id_token) return { ok: false, error: `Google sign-in failed (${j.error_description || j.error || r.status}).` };
      const w = getWin(); if (w) { if (w.isMinimized()) w.restore(); w.focus(); }
      return { ok: true, idToken: j.id_token };
    } catch (e) { return { ok: false, error: 'Can\'t reach Google. Check your connection.' }; }
  });
}

module.exports = { setup };
