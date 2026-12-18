// End-to-end smoke test: launches the built Electron app against a throwaway data folder,
// clicks through every view, and checks that notes survive a restart.
// Usage: npm test   (on Linux CI, run under xvfb-run). Screenshots go to $SHOTS if set.
import { _electron } from 'playwright-core';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import electronPath from 'electron';

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'slipbox-test-'));
const shots = process.env.SHOTS;
const errors = [];
let step = 0;

async function launch() {
  const app = await _electron.launch({ executablePath: electronPath, args: ['.', ...(process.getuid && process.getuid() === 0 ? ['--no-sandbox'] : [])], env: { ...process.env, SLIPBOX_DATA_DIR: dataDir } });
  const page = await app.firstWindow();
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('pageerror', e => errors.push(String(e)));
  await page.setViewportSize({ width: 1440, height: 900 }).catch(() => {});
  await page.waitForLoadState('domcontentloaded');
  return { app, page };
}
const shot = async (page, name) => { if (shots) { fs.mkdirSync(shots, { recursive: true }); await page.screenshot({ path: path.join(shots, `${String(++step).padStart(2, '0')}-${name}.png`) }); } };
const check = (cond, msg) => { if (!cond) throw new Error('FAILED: ' + msg); console.log('ok -', msg); };
const settle = page => page.waitForTimeout(450);

let { app, page } = await launch();
try {
  await page.getByText('Your slip-box is empty').waitFor();
  check(true, 'first launch shows the empty slip-box');
  await shot(page, 'empty');

  // Capture a fleeting note with N
  await page.keyboard.press('n');
  await page.getByPlaceholder('What just occurred to you?').fill('Smoke test thought about slip-boxes');
  await shot(page, 'capture');
  await page.getByRole('button', { name: 'Save to inbox' }).click();
  await page.getByText('Saved to inbox.').waitFor();
  check(true, 'capture saves to the inbox');

  // Process it into permanent note 1
  await page.locator('nav').getByText('Inbox', { exact: true }).click();
  await settle(page);
  await page.getByText('Smoke test thought about slip-boxes').first().click();
  await page.getByPlaceholder('State it as a claim').fill('Notes are a thinking partner');
  await page.getByPlaceholder(/Explain it\. Why is it true/).fill('Writing a note in your own words forces you to understand it before you file it.');
  await page.getByText('Your first note').click();
  await shot(page, 'process');
  await page.getByRole('button', { name: /File as 1/ }).click();
  await page.getByText('Filed as 1.').waitFor();
  check(await page.getByRole('heading', { name: 'Notes are a thinking partner' }).isVisible(), 'filing creates note 1 and opens it');
  await settle(page);
  await shot(page, 'note-1');

  // Wait for the debounced save, then restart and check persistence
  await page.waitForTimeout(900);
  await app.close();
  ({ app, page } = await launch());
  await page.getByRole('heading', { name: 'Notes are a thinking partner' }).waitFor();
  check(true, 'note 1 survives a restart');
  const file = JSON.parse(fs.readFileSync(path.join(dataDir, 'slipbox.json'), 'utf8'));
  check(file.d.notes.length === 1 && file.d.fleeting.length === 0, 'data file holds 1 note and an empty inbox');

  // Sources: the optional Link field
  await page.locator('nav').getByText('Sources', { exact: true }).click();
  await page.getByText('Your reference manager').waitFor();
  await page.getByPlaceholder('Title', { exact: true }).fill('Smoke Book');
  await page.getByPlaceholder('Link (optional)').fill('not a link');
  await page.getByRole('button', { name: 'Add source' }).click();
  check(await page.getByText("That doesn't look like a web address.").isVisible(), 'a bad link is refused with a plain message');
  await page.getByPlaceholder('Link (optional)').fill('www.example.org/book');
  await page.getByRole('button', { name: 'Add source' }).click();
  await page.getByText('Source added.').waitFor();
  const link = page.getByRole('link', { name: /example\.org/ });
  check(await link.getAttribute('href') === 'https://www.example.org/book', 'a source saves its link and shows the site name');
  await page.getByTitle('Smoke Book').waitFor().catch(() => {});
  await page.getByPlaceholder('Title', { exact: true }).fill('Linkless Paper');
  await page.getByRole('button', { name: 'Add source' }).click();
  await page.getByRole('button', { name: '+ Link' }).click();
  check(await page.getByText('Your reference manager').isVisible(), '“+ Link” edits in place without opening the source');
  await page.getByLabel('Link', { exact: true }).fill('doi:10.1000/xyz');
  await shot(page, 'source-link-edit');
  await page.keyboard.press('Enter');
  check(await page.getByRole('link', { name: /doi\.org/ }).getAttribute('href') === 'https://doi.org/10.1000/xyz', 'a link can be added to an existing source, and a DOI becomes a doi.org link');
  await page.getByRole('button', { name: 'Edit link' }).first().click();
  await page.getByLabel('Link', { exact: true }).fill('');
  await page.getByRole('button', { name: 'Save link' }).click();
  await page.waitForTimeout(900);
  const srcs = JSON.parse(fs.readFileSync(path.join(dataDir, 'slipbox.json'), 'utf8')).d.sources;
  check(srcs.length === 2 && !('url' in srcs.find(x => x.title === 'Smoke Book')) && srcs.find(x => x.title === 'Linkless Paper').url === 'https://doi.org/10.1000/xyz', 'emptying the link removes it from the saved file');
  await shot(page, 'source-links');

  // Sample slip-box via Settings
  await page.keyboard.press(process.platform === 'darwin' ? 'Meta+,' : 'Control+,').catch(() => {});
  if (!(await page.getByText('Method coaching').isVisible().catch(() => false))) { await page.locator('aside button', { hasText: '⋯' }).click(); await page.getByText('Settings & data').click(); }
  await shot(page, 'settings');
  await page.getByRole('button', { name: 'Load the sample slip-box' }).click();
  await page.getByRole('alertdialog').getByRole('textbox').fill('replace');
  await page.getByRole('button', { name: 'Load sample' }).click();
  await page.getByRole('heading', { name: /Cognitive diversity pays off most/ }).waitFor();
  check(true, 'sample slip-box loads and opens 2a1');
  await settle(page);
  await shot(page, 'sample-note');

  for (const [label, expect] of [['Inbox', 'Fleeting notes are reminders'], ['Review', 'Links without a reason'], ['Graph', 'Legend'], ['Literature notes', 'While reading'], ['Sources', 'Your reference manager'], ['Index', 'Entry points, not categories'], ['Projects', 'Never start from a blank page']]) {
    await page.locator('nav').getByText(label, { exact: true }).click();
    await page.getByText(expect).first().waitFor();
    await settle(page);
    check(true, `${label} view renders`);
    await shot(page, label.toLowerCase().replace(/\s+/g, '-'));
  }

  // Graph: whole box
  await page.locator('nav').getByText('Graph', { exact: true }).click();
  await page.getByRole('button', { name: 'Whole box' }).click();
  await settle(page);
  await shot(page, 'graph-whole');

  // Palette search + jump to ID
  await page.keyboard.press('Control+k');
  await page.getByPlaceholder(/Search notes, sources/).fill('3b');
  await shot(page, 'palette');
  await page.keyboard.press('Enter');
  await page.getByRole('heading', { name: 'In open critique, the loudest framing wins' }).waitFor();
  check(true, 'palette jumps to note 3b');

  // Focus mode
  await settle(page);
  await page.keyboard.press('f');
  await settle(page);
  check(await page.getByRole('button', { name: 'Exit focus' }).isVisible(), 'F enters focus mode');
  await shot(page, 'focus');
  await page.keyboard.press('Escape');
  await settle(page);

  // Collapse the sidebar
  await page.keyboard.press('[');
  await settle(page);
  check(await page.getByRole('button', { name: 'Expand sidebar' }).isVisible(), '[ collapses the sidebar to a rail');
  await shot(page, 'rail');
  await page.keyboard.press('[');
  await settle(page);

  // Split dialog
  await page.getByRole('button', { name: 'Split note' }).click();
  await page.getByText('Split into two notes').waitFor();
  check(true, 'split dialog opens');
  await shot(page, 'split');
  await page.keyboard.press('Escape');

  // Dark mode: palette command, every view, then the Settings toggle and the account menu item
  const theme = () => page.evaluate(() => document.documentElement.dataset.theme);
  check(await theme() === 'light', 'starts in the light theme (system default)');
  await page.keyboard.press('Control+k');
  await page.getByPlaceholder(/Search notes, sources/).fill('dark mode');
  await page.keyboard.press('Enter');
  await page.waitForTimeout(500);
  check(await theme() === 'dark', 'palette command switches to dark mode');
  check(await page.evaluate(() => localStorage.getItem('slipbox.theme')) === 'dark', 'theme saved to localStorage');
  await shot(page, 'dark-note');
  for (const label of ['Inbox', 'Review', 'Graph', 'Literature notes', 'Sources', 'Index', 'Projects']) {
    await page.locator('nav').getByText(label, { exact: true }).click();
    await settle(page);
    await shot(page, 'dark-' + label.toLowerCase().replace(/\s+/g, '-'));
  }
  await page.locator('aside button', { hasText: '⋯' }).click();
  check(await page.getByText('Light mode', { exact: true }).isVisible(), 'account menu offers "Light mode" while dark');
  await page.getByText('Settings & data').click();
  await settle(page);
  await shot(page, 'dark-settings');
  check(await page.getByRole('radio', { name: 'Dark' }).getAttribute('aria-checked') === 'true', 'Settings shows Dark selected');
  await page.getByRole('radio', { name: 'Light' }).click();
  await page.waitForTimeout(500);
  check(await theme() === 'light', 'Settings → Light switches back');
  await page.getByRole('radio', { name: 'Dark' }).click();
  await page.waitForTimeout(500);
  await page.keyboard.press('Escape');

  // The theme survives a restart and is applied before the app renders
  await page.waitForTimeout(900);
  await app.close();
  ({ app, page } = await launch());
  check(await page.evaluate(() => document.documentElement.dataset.theme) === 'dark', 'dark theme is set before first render after restart');
  await page.locator('aside button', { hasText: '⋯' }).click(); // reopens where we left off
  await page.getByText('Light mode', { exact: true }).click();
  await page.waitForTimeout(500);
  check(await page.evaluate(() => document.documentElement.dataset.theme) === 'light', 'account menu switches to light mode');

  // Narrow window layouts
  for (const [w, name] of [[1000, 'stacked'], [760, 'tablet'], [420, 'phone']]) {
    await page.setViewportSize({ width: w, height: 860 });
    await settle(page);
    await shot(page, name);
  }
  check(errors.length === 0, 'no console errors' + (errors.length ? ': ' + errors.join(' | ') : ''));
  console.log('\nAll smoke checks passed.');
} catch (e) {
  console.error(e.message);
  if (errors.length) console.error('Console errors:', errors);
  await shot(page, 'failure').catch(() => {});
  process.exitCode = 1;
} finally {
  await app.close().catch(() => {});
  fs.rmSync(dataDir, { recursive: true, force: true });
}
