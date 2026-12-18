// End-to-end checks for the Mac items (D1 to D8), on the sample slip-box, in the built Electron app.
// Usage: npm test (runs after smoke.mjs). On headless Linux: xvfb-run -a npm test. Screenshots go to $SHOTS if set.
import { _electron } from 'playwright-core';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import electronPath from 'electron';
import { SB } from '../src/core.js';

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'slipbox-features-'));
fs.writeFileSync(path.join(dataDir, 'slipbox.json'), JSON.stringify({ app: 'slipbox', version: 2, d: SB.SEED(), cur: '2a1', view: 'note', prefs: { coach: 'strong' }, profile: { name: 'Test' } }));
const shots = process.env.SHOTS;
const errors = [];
let step = 0;
const MOD = process.platform === 'darwin' ? 'Meta' : 'Control';

async function launch() {
  const app = await _electron.launch({ executablePath: electronPath, args: ['.', ...(process.getuid && process.getuid() === 0 ? ['--no-sandbox'] : [])], env: { ...process.env, SLIPBOX_DATA_DIR: dataDir } });
  const page = await app.firstWindow();
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', e => errors.push(String(e)));
  await page.setViewportSize({ width: 1440, height: 900 }).catch(() => {});
  await page.waitForLoadState('domcontentloaded');
  return { app, page };
}
const shot = async (page, name) => { if (shots) { fs.mkdirSync(shots, { recursive: true }); await page.screenshot({ path: path.join(shots, `f${String(++step).padStart(2, '0')}-${name}.png`) }); } };
const check = (cond, msg) => { if (!cond) throw new Error('FAILED: ' + msg); console.log('ok -', msg); };
const settle = page => page.waitForTimeout(450);
const saved = async page => { await page.waitForTimeout(900); return JSON.parse(fs.readFileSync(path.join(dataDir, 'slipbox.json'), 'utf8')).d; };
const note = (d, id) => d.notes.find(n => n.id === id);

let { app, page } = await launch();
try {
  await page.getByRole('heading', { name: /Cognitive diversity pays off most/ }).waitFor();
  await settle(page);

  // --- D1 Formatting and [[ -----------------------------------------------------------
  await page.getByRole('button', { name: 'Edit', exact: true }).click();
  const ed = page.getByRole('textbox', { name: 'Text of note 2a1' });
  await ed.waitFor();
  await ed.click();
  await page.keyboard.press(`${MOD}+End`);
  await page.keyboard.press('Enter');
  await page.keyboard.press('Enter');
  await page.keyboard.type('The **frame** decides, see [[conv');
  const pop = page.getByRole('listbox', { name: 'Link suggestions' });
  await pop.waitFor();
  const opts = await pop.getByRole('option').allInnerTexts();
  check(opts[0].includes('2a') && opts[1].includes('2a2') && /New note/.test(opts[opts.length - 1]), '[[conv opens the popover: matching notes by ID order, then New note');
  await shot(page, 'link-popover');
  await page.keyboard.press('ArrowDown');
  await page.keyboard.press('ArrowDown');
  await page.keyboard.press('ArrowUp');
  await page.keyboard.press('Enter');
  check(!(await pop.isVisible().catch(() => false)), 'Return picks the note and closes the popover');
  let d = await saved(page);
  check(note(d, '2a1').body.endsWith('The **frame** decides, see [[2a2]]'), 'the body stores Markdown and [[2a2]]');
  // markers hide on lines the caret isn't on
  await page.keyboard.press(`${MOD}+Home`);
  await settle(page);
  const hidden = await page.locator('.sbx-ed .ln:not(.cur) .mk').first().evaluate(el => getComputedStyle(el).display);
  check(hidden === 'none', 'markers hide on lines the caret is not on');
  await page.keyboard.press(`${MOD}+End`);
  await settle(page);
  const shown = await page.locator('.sbx-ed .ln.cur .mk').first().evaluate(el => getComputedStyle(el).display);
  check(shown === 'inline', 'markers show on the caret line');
  check(!(await pop.isVisible().catch(() => false)), 'the caret lands after a closing ]], so the popover stays closed');
  await shot(page, 'live-markdown');
  // ⌘B on a selection, then undo
  await page.keyboard.press('Enter');
  await page.keyboard.type('plain word');
  await page.keyboard.press('Shift+ArrowLeft'); await page.keyboard.press('Shift+ArrowLeft'); await page.keyboard.press('Shift+ArrowLeft'); await page.keyboard.press('Shift+ArrowLeft');
  const before = (await saved(page)).notes.find(n => n.id === '2a1').body;
  await page.keyboard.press(`${MOD}+b`);
  d = await saved(page);
  check(note(d, '2a1').body === before.replace(/plain word$/, 'plain **word**'), `${MOD}+B wraps the selection in **`);
  await page.keyboard.press(`${MOD}+b`);
  d = await saved(page);
  check(note(d, '2a1').body === before, `${MOD}+B again unwraps it`);
  await page.keyboard.press(`${MOD}+Shift+h`);
  d = await saved(page);
  check(note(d, '2a1').body.endsWith('plain ==word=='), `${MOD}+Shift+H highlights`);
  await page.keyboard.press(`${MOD}+z`);
  d = await saved(page);
  check(note(d, '2a1').body === before, `${MOD}+Z undoes it`);
  // a list continues on Return
  await page.keyboard.press(`${MOD}+End`);
  await page.keyboard.press('Enter');
  await page.keyboard.type('- one');
  await page.keyboard.press('Enter');
  await page.keyboard.type('two');
  d = await saved(page);
  check(note(d, '2a1').body.endsWith('- one\n- two'), 'Return continues a list');
  // New note from the popover
  await page.keyboard.press('Enter'); await page.keyboard.press('Enter');
  await page.keyboard.type('[[A brand new idea');
  await pop.waitFor();
  await pop.getByRole('option', { name: /New note/ }).click();
  d = await saved(page);
  const made = d.notes.find(n => n.title === 'A brand new idea');
  check(!!made && made.id === '2a1a' && note(d, '2a1').body.includes('[[2a1a]]'), '“New note” files the next note after this one and links it');
  // reading view renders formatting
  await page.getByRole('button', { name: 'Done', exact: true }).click();
  await settle(page);
  check(await page.locator('.sbx-fmt .b', { hasText: 'frame' }).isVisible(), 'reading view shows bold without markers');
  check(await page.locator('.sbx-fmt .k-li').count() >= 2, 'reading view shows the list');
  await shot(page, 'reading-formatted');

  check(!errors.length, 'no console errors' + (errors.length ? ': ' + errors.join(' | ') : ''));
  console.log('\nAll feature checks passed.');
} catch (e) {
  console.error(e.message || e);
  if (errors.length) console.error('Console errors:', errors);
  await shot(page, 'failure').catch(() => {});
  process.exitCode = 1;
} finally {
  await app.close().catch(() => {});
  fs.rmSync(dataDir, { recursive: true, force: true });
}
