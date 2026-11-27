// Theme: 'system' | 'light' | 'dark', saved per browser in localStorage ('slipbox.theme').
// The first paint is handled by the boot script in vite.config.js; this module keeps <html data-theme>
// in sync afterwards, follows the OS while the setting is 'system', and tells Electron so native UI
// (menus, dialogs, window background) matches.
const KEY = 'slipbox.theme';
const mq = typeof matchMedia !== 'undefined' ? matchMedia('(prefers-color-scheme: dark)') : null;

export function getThemeSetting() {
  try { const t = localStorage.getItem(KEY); return t === 'light' || t === 'dark' ? t : 'system'; } catch (e) { return 'system'; }
}
export const resolveTheme = setting => setting === 'dark' || (setting !== 'light' && !!(mq && mq.matches)) ? 'dark' : 'light';

function paint(resolved, animate) {
  const root = document.documentElement;
  if (root.dataset.theme === resolved) return;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (animate && document.startViewTransition && !reduce) document.startViewTransition(() => { root.dataset.theme = resolved; });
  else root.dataset.theme = resolved;
}
function tellNative(setting) { try { if (window.slipbox && window.slipbox.setTheme) window.slipbox.setTheme(setting); } catch (e) {} }

export function setThemeSetting(setting) {
  try { if (setting === 'system') localStorage.removeItem(KEY); else localStorage.setItem(KEY, setting); } catch (e) {}
  tellNative(setting);
  paint(resolveTheme(setting), true);
}

// Live-follow the OS while the setting is 'system'. Returns an unsubscribe function.
export function watchSystemTheme(onChange) {
  tellNative(getThemeSetting());
  paint(resolveTheme(getThemeSetting()), false);
  if (!mq) return () => {};
  const h = () => { if (getThemeSetting() === 'system') { paint(resolveTheme('system'), true); onChange && onChange(); } };
  mq.addEventListener('change', h);
  return () => mq.removeEventListener('change', h);
}
