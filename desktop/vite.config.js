import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { createHash } from 'node:crypto';

// Runs in <head> before first paint: picks the saved theme ('system' | 'light' | 'dark', per browser)
// and sets <html data-theme>, so the app never flashes the wrong colours. Keep in sync with src/theme.js.
const THEME_BOOT = "(function(){var d=document.documentElement,t='system';try{t=localStorage.getItem('slipbox.theme')||'system'}catch(e){}var k=t==='dark'||(t!=='light'&&window.matchMedia&&matchMedia('(prefers-color-scheme: dark)').matches);d.dataset.theme=k?'dark':'light'})();";
const BOOT_HASH = createHash('sha256').update(THEME_BOOT).digest('base64');
const themeBoot = () => ({ name: 'slipbox-theme-boot', transformIndexHtml: () => [{ tag: 'script', children: THEME_BOOT, injectTo: 'head-prepend' }] });

// Strict CSP for the packaged app only (the dev server needs inline scripts for hot reload).
// The theme boot script is allowed by its hash, nothing else inline.
// connect-src: Firebase (sign-in, tokens, Firestore) and, for the test harness only, the emulators on this computer.
const CONNECT = "'self' https://identitytoolkit.googleapis.com https://securetoken.googleapis.com https://firestore.googleapis.com https://firebaseinstallations.googleapis.com http://127.0.0.1:9099 http://127.0.0.1:8080";
const CSP = `default-src 'self'; script-src 'self' 'sha256-${BOOT_HASH}'; style-src 'self' 'unsafe-inline'; font-src 'self' data:; img-src 'self' data: blob:; connect-src ${CONNECT}`;
const csp = () => ({ name: 'slipbox-csp', apply: 'build', transformIndexHtml: () => [{ tag: 'meta', attrs: { 'http-equiv': 'Content-Security-Policy', content: CSP }, injectTo: 'head-prepend' }] });

// The renderer is loaded from disk (file://) in the packaged app, so asset paths must be relative.
export default defineConfig({
  base: './',
  plugins: [react(), themeBoot(), csp()],
  build: { outDir: 'dist', emptyOutDir: true, target: 'chrome130' },
  server: { port: 5183, strictPort: true }
});
