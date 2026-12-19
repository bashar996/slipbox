// End-to-end checks for the Mac items (D1 to D8), on the sample slip-box, in the built Electron app.
// Usage: npm test (runs after smoke.mjs). On headless Linux: xvfb-run -a npm test. Screenshots go to $SHOTS if set.
import { _electron } from 'playwright-core';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import electronPath from 'electron';
import { SB } from '../src/core.js';
import { testPdf } from './make-test-pdf.mjs';

const dataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'slipbox-features-'));
fs.writeFileSync(path.join(dataDir, 'slipbox.json'), JSON.stringify({ app: 'slipbox', version: 2, d: SB.SEED(), cur: '2a1', view: 'note', prefs: { coach: 'strong' }, profile: { name: 'Test' } }));
const shots = process.env.SHOTS;
const errors = [];
let step = 0;
const MOD = process.platform === 'darwin' ? 'Meta' : 'Control';

async function launch() {
  const app = await _electron.launch({ executablePath: electronPath, args: ['.', ...(process.getuid && process.getuid() === 0 ? ['--no-sandbox'] : [])], env: { ...process.env, SLIPBOX_DATA_DIR: dataDir, SLIPBOX_TEST: '1' } });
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

  // --- D2 Link types and drag to link --------------------------------------------------
  const card = id => page.locator(`[data-link="${id}"]`);
  await card('1b').getByRole('combobox', { name: /Link type for 1b/ }).selectOption('supports');
  d = await saved(page);
  check(note(d, '2a1').links.find(l => l.to === '1b').type === 'supports', 'the type chip sets a link type');
  check(!('type' in note(d, '2a1').links.find(l => l.to === '1a2')), 'other links stay untyped, with no type key');
  await card('1b').getByRole('combobox').selectOption('');
  d = await saved(page);
  check(!('type' in note(d, '2a1').links.find(l => l.to === '1b')), '“No type” removes the type again');
  await card('1b').getByRole('combobox').selectOption('supports');
  // drag a note from the sidebar onto the side panel
  const tree = id => page.locator(`[draggable="true"][aria-label^="${id} "]`).first();
  await tree('3b').dragTo(page.getByText('Drop a note here to link it'));
  const sheet = page.getByRole('dialog', { name: 'Why are they linked?' });
  await sheet.waitFor();
  check(await sheet.getByRole('button', { name: 'Link', exact: true }).isDisabled(), 'dragging a note onto the panel asks why; Link waits for a reason');
  await sheet.getByRole('radio', { name: 'Contradicts' }).click();
  await sheet.getByRole('textbox', { name: 'Reason for the link' }).fill('Says the loudest frame wins, not the most diverse.');
  await shot(page, 'link-sheet');
  await page.keyboard.press(`${MOD}+Enter`);
  await sheet.waitFor({ state: 'hidden' });
  d = await saved(page);
  let l3 = note(d, '2a1').links.find(l => l.to === '3b');
  check(l3 && l3.type === 'contradicts' && l3.reason.startsWith('Says the loudest'), 'the sheet saves the reason and the type');
  check(await card('3b').getByRole('combobox').evaluate(el => el.value) === 'contradicts', 'the card shows the Contradicts chip');
  await shot(page, 'link-types');
  // right-click › Link to… (the menu twin). The native menu is answered from the main process.
  await app.evaluate(({ ipcMain }) => { ipcMain.removeHandler('menu:popup'); ipcMain.handle('menu:popup', (_e, items) => { global.__lastMenu = items; return 'link'; }); });
  await tree('1').click({ button: 'right' });
  await sheet.waitFor();
  const menuItems = await app.evaluate(() => global.__lastMenu.map(i => i.label || '—'));
  check(menuItems.includes('Link 2a1 to 1…'), 'right-click on a note offers “Link 2a1 to 1…”');
  await page.keyboard.press('Escape');
  await sheet.waitFor({ state: 'hidden' });
  d = await saved(page);
  check(!note(d, '2a1').links.some(l => l.to === '1'), 'Escape closes the sheet without linking');
  // the picker opens the same sheet
  await page.getByRole('combobox', { name: 'Link to another note' }).selectOption('1');
  await sheet.waitFor();
  await sheet.getByRole('textbox').fill('Where the whole thread starts.');
  await sheet.getByRole('button', { name: 'Link', exact: true }).click();
  d = await saved(page);
  l3 = note(d, '2a1').links.find(l => l.to === '1');
  check(l3 && l3.reason && !('type' in l3), 'the picker links through the same sheet, untyped when no type is chosen');

  // --- D3 Side panel switcher -----------------------------------------------------------
  const sideTabs = page.getByRole('radiogroup', { name: 'Side panel' });
  check(await sideTabs.getByRole('radio', { name: 'Links' }).getAttribute('aria-checked') === 'true', 'the side panel opens on Links');
  await sideTabs.getByRole('radio', { name: 'Links' }).focus();
  await page.keyboard.press('ArrowRight');
  const mapPanel = page.getByRole('region', { name: 'Map around 2a1' });
  await mapPanel.waitFor();
  check(await mapPanel.getByRole('button', { name: /^3b, / }).isVisible(), 'arrow keys move to Map; linked notes are dots you can press');
  const legend = await mapPanel.getByLabel('Legend').innerText();
  check(/Contradicts/.test(legend) && /Supports/.test(legend) && /Sequence/.test(legend), 'the map legend names the link types it shows');
  const redDash = await mapPanel.locator('line').evaluateAll(ls => ls.some(l => l.getAttribute('stroke-dasharray') === '5 4' && /accent/.test(l.style.stroke)));
  check(redDash, 'a Contradicts link is drawn red and dashed');
  await shot(page, 'side-map');
  await page.keyboard.press('ArrowRight');
  const sugPanel = page.getByRole('region', { name: 'Suggested links' });
  await sugPanel.waitFor();
  const firstSug = sugPanel.locator('[data-suggest]').first();
  const sid = await firstSug.getAttribute('data-suggest');
  check(!!sid && /Both mention/.test(await firstSug.innerText()), `Suggested offers ${sid} with what both notes mention`);
  await shot(page, 'side-suggested');
  await firstSug.getByRole('button', { name: 'Not related' }).click();
  await page.waitForTimeout(300);
  check(!(await sugPanel.locator(`[data-suggest="${sid}"]`).count()), '“Not related” hides it');
  await page.getByRole('status').getByRole('button', { name: 'Undo' }).click();
  await sugPanel.locator(`[data-suggest="${sid}"]`).waitFor();
  d = await saved(page);
  check(!note(d, '2a1').links.some(l => l.to === sid), 'Undo brings it back, and nothing was linked on its own');
  await sugPanel.locator(`[data-suggest="${sid}"]`).getByRole('button', { name: `Link 2a1 to ${sid}…` }).click();
  await sheet.waitFor();
  await page.keyboard.press('Escape');
  await sideTabs.getByRole('radio', { name: 'Links' }).click();

  // --- D4 Split view and face-off ------------------------------------------------------
  await card('1b').locator('a').nth(1).click({ modifiers: ['ControlOrMeta'] });
  const besideOf = id => page.getByRole('region', { name: new RegExp('^Beside: ' + id + ' ') });
  await besideOf('1b').waitFor();
  check(await page.getByRole('heading', { name: /Cognitive diversity pays off most/ }).isVisible(), '⌘-click a link opens it beside the note; the note stays');
  check(!(await page.locator('.faceoff-pill').count()), 'a Supports link opens a plain split, no face-off');
  const div = page.getByRole('separator', { name: 'Resize split' });
  await div.focus(); await page.keyboard.press('ArrowRight');
  check(await div.getAttribute('aria-valuenow') === '55', 'the divider resizes from the keyboard');
  const box = await div.boundingBox();
  await page.mouse.move(box.x + 6, box.y + 200); await page.mouse.down(); await page.mouse.move(box.x - 120, box.y + 200, { steps: 4 }); await page.mouse.up();
  check(+(await div.getAttribute('aria-valuenow')) < 50, 'and by dragging');
  await page.keyboard.press('Escape');
  await besideOf('1b').waitFor({ state: 'hidden' });
  check(true, 'esc closes the split');
  // a Contradicts link opens as a face-off
  await card('3b').locator('a').nth(1).click({ modifiers: ['ControlOrMeta'] });
  await besideOf('3b').waitFor();
  check((await page.locator('.faceoff-pill').innerText()).includes('Contradicts'), 'a Contradicts link opens as a face-off');
  check(await page.getByText('Why you linked them').isVisible(), 'the face-off shows why you linked them');
  await shot(page, 'faceoff');
  await page.getByRole('button', { name: 'Resolve with a new note' }).click();
  await page.getByRole('textbox', { name: 'What resolves it?' }).fill('Diversity pays off only once critique stops rewarding confidence');
  await shot(page, 'faceoff-resolve');
  await page.getByRole('button', { name: 'File as 2a1b' }).click();
  await page.getByRole('textbox', { name: 'Text of note 2a1b' }).waitFor();
  d = await saved(page);
  const res = note(d, '2a1b');
  check(res && res.links.length === 2 && res.links.every(l => /Resolves the contradiction between 2a1 and 3b/.test(l.reason)), 'Resolve files 2a1b after 2a1, linked to both, and opens it to explain');
  check(!SB.openContradictions(d.notes.filter(n => !n.deleted)).some(c => [c.from, c.to].sort().join() === '2a1,3b'), 'the contradiction no longer counts as open');
  // the Layout control and the right-click twin
  await page.getByRole('button', { name: 'Done', exact: true }).click();
  await page.getByRole('radio', { name: 'Split' }).click();
  await besideOf('3b').waitFor();
  await page.getByRole('radio', { name: 'Single' }).click();
  await besideOf('3b').waitFor({ state: 'hidden' });
  await app.evaluate(({ ipcMain }) => { ipcMain.removeHandler('menu:popup'); ipcMain.handle('menu:popup', () => 'beside'); });
  await tree('1').click({ button: 'right' });
  await besideOf('1').waitFor();
  check(true, 'Single | Split and right-click › Open Beside work too');
  await page.keyboard.press('Escape');
  await page.locator(`[draggable="true"][aria-label^="2a1 "]`).first().click();
  await page.getByRole('heading', { name: /Cognitive diversity pays off most/ }).waitFor();

  // --- D5 Inbox Sort -----------------------------------------------------------------
  await page.locator('nav, aside').getByText('Inbox', { exact: true }).first().click();
  await page.getByRole('radio', { name: 'Sort' }).click();
  const slip = id => page.locator(`[data-slip="${id}"]`);
  await slip('f3').click();
  await slip('f4').click({ modifiers: ['ControlOrMeta'] });
  check(await slip('f3').getAttribute('aria-selected') === 'true' && await slip('f4').getAttribute('aria-selected') === 'true', 'Sort: ⌘-click selects several slips');
  await page.locator('[data-sort-row="2a"]').waitFor();
  await shot(page, 'sort');
  await slip('f3').dragTo(page.locator('[data-sort-row="2a"]'));
  await page.getByRole('button', { name: /File as\s*2a3/ }).waitFor();
  check(true, 'dropping both on 2a opens Process with “File as 2a3” chosen');
  check(/under 2a/.test(await slip('f4').innerText()), 'the other slip keeps its place: “under 2a”');
  d = await saved(page);
  check(!d.notes.some(n => n.id === '2a3'), 'no note is made until you write it in your own words');
  // the keyboard twin: right-click › Link To… opens a picker
  await app.evaluate(({ ipcMain }) => { ipcMain.removeHandler('menu:popup'); ipcMain.handle('menu:popup', (_e, items) => { global.__lastMenu = items; return 'link'; }); });
  await slip('f1').click({ button: 'right' });
  const picker = page.getByRole('dialog', { name: 'Link to…' });
  await picker.waitFor();
  check((await app.evaluate(() => global.__lastMenu.map(i => i.label || '—'))).includes('File Under…'), 'right-click a slip offers File Under… and Link To…');
  await picker.getByRole('combobox').fill('1b');
  await page.keyboard.press('Enter');
  await picker.waitFor({ state: 'hidden' });
  check(await page.locator('main').getByText('Diverse framings feel inefficient', { exact: false }).first().isVisible(), 'Link To… 1b opens the slip in Process with 1b linked');
  await shot(page, 'sort-linked');

  // --- D6 Capture from anywhere --------------------------------------------------------
  const before6 = (await saved(page)).fleeting.length;
  await app.evaluate(() => global.__slipboxCapture({ page: { app: 'Safari', title: 'Why brainstorms stall', url: 'https://www.hbr.org/brainstorms' } }));
  let qc = null;
  for (let i = 0; i < 40 && !qc; i++) { qc = app.windows().find(w => w.url().endsWith('#capture')); if (!qc) await page.waitForTimeout(150); }
  check(!!qc, 'the global shortcut opens a floating note in its own window');
  qc.on('pageerror', e => errors.push('capture: ' + e));
  const qbox = qc.getByRole('textbox', { name: 'Fleeting note' });
  await qbox.waitFor();
  await qc.getByText('From Safari: “Why brainstorms stall”, hbr.org').waitFor();
  check(true, 'it picks up the page you were reading');
  await qbox.fill('Brainstorms stall when nobody owns the frame');
  if (shots) await qc.screenshot({ path: path.join(shots, `f${String(++step).padStart(2, '0')}-quick-capture.png`) });
  await qbox.press('Enter');
  await page.waitForFunction(n => document.body.innerText.includes('Brainstorms stall when nobody owns the frame') || n < 0, before6).catch(() => {});
  d = await saved(page);
  const qs = d.fleeting[0];
  check(d.fleeting.length === before6 + 1 && qs.origin === 'Desktop' && qs.text === 'Brainstorms stall when nobody owns the frame\n— Why brainstorms stall · https://www.hbr.org/brainstorms', 'Return files it to the inbox, with the page, origin Desktop');
  const trayItems = await app.evaluate(() => global.__slipboxTray || []);
  check(trayItems.includes(`Inbox · ${d.fleeting.length}`) && trayItems.some(l => /^Revisit a Note: /.test(l)) && trayItems.includes('New Fleeting Note'), 'the menu bar extra shows New Fleeting Note, a note to revisit and the inbox count');
  const dropFile = path.join(dataDir, 'dropped.txt');
  fs.writeFileSync(dropFile, 'Silent sketching before critique\n');
  await app.evaluate((_e, f) => global.__slipboxOpenFile(f), dropFile);
  d = await saved(page);
  check(d.fleeting[0].text === 'Silent sketching before critique\n— dropped.txt', 'a text file dropped on the Dock becomes a slip');

  // --- D7 Highlights import ----------------------------------------------------------
  await app.evaluate(({ BrowserWindow }) => { const w = BrowserWindow.getAllWindows().find(x => !x.webContents.getURL().endsWith('#capture')); w.webContents.send('menu', 'importHighlights'); });
  const imp = page.getByRole('dialog', { name: 'Import highlights' });
  await imp.waitFor();
  check(true, 'File › Import Highlights… (⌘⇧I) opens the sheet');
  const clip = path.join(dataDir, 'My Clippings.txt');
  fs.writeFileSync(clip, `Range: Why Generalists Triumph (David Epstein)\n- Your Highlight on page 112 | Location 1700 | Added on Monday\n\nTeams converge faster when everyone judges ideas against one shared rubric.\n==========\nRange: Why Generalists Triumph (David Epstein)\n- Your Highlight on page 77 | Location 1200 | Added on Monday\n\nBreadth of experience lets you see analogies others miss.\n==========\nRange: Why Generalists Triumph (David Epstein)\n- Your Highlight on page 54 | Location 900 | Added on Monday\n\nThe most effective learners use interleaved practice.\n==========\n`);
  const pdfFile = path.join(dataDir, 'team-rituals.pdf');
  fs.writeFileSync(pdfFile, testPdf());
  await imp.getByLabel('Choose a highlights file').setInputFiles([clip, pdfFile]);
  await imp.getByRole('option', { name: /Team Rituals/ }).waitFor();
  check(/3 new/.test(await imp.getByRole('option', { name: /Range/ }).innerText()), 'My Clippings.txt shows the book with 3 new highlights');
  await imp.getByRole('checkbox', { name: /interleaved practice/ }).uncheck();
  check(await imp.getByRole('button', { name: 'Send 2 to inbox' }).isVisible(), 'unchecking one leaves “Send 2 to inbox”');
  await shot(page, 'import');
  await imp.getByRole('button', { name: 'Send 2 to inbox' }).click();
  d = await saved(page);
  const rangeSrc = d.sources.find(x => x.title === 'Range: Why Generalists Triumph');
  const rangeLit = rangeSrc && d.lit.filter(l => l.src === rangeSrc.id);
  check(rangeLit && rangeLit.length === 1 && rangeLit[0].text.split('\n').length === 2 && d.fleeting.filter(f => f.origin.startsWith('Kindle · Range')).length === 2, 'two slips go to the inbox and one literature note holds both, with pages');
  await imp.getByRole('option', { name: /Team Rituals/ }).click();
  check(await imp.getByRole('checkbox', { name: /Rituals make critique safe enough to disagree/ }).isChecked(), 'a PDF’s highlight is read with its text');
  check(/p\. 12/.test(await imp.innerText()), 'with its page label');
  await imp.getByRole('button', { name: 'Send 1 to inbox' }).click();
  d = await saved(page);
  check(d.fleeting.some(f => f.origin === 'PDF · Team Rituals' && /Your note: the key line/.test(f.text)), 'the PDF highlight goes to the inbox with its comment');
  await imp.getByLabel('Choose a highlights file').setInputFiles([clip]);
  await imp.getByRole('option', { name: /Range/ }).click();
  check(/1 new/.test(await imp.getByRole('option', { name: /Range/ }).innerText()), 'importing the same file again skips what is already in the box');
  await page.keyboard.press('Escape');
  await imp.waitFor({ state: 'hidden' });

  // --- D8 Graph filters -----------------------------------------------------------
  await page.locator('nav').getByText('Graph', { exact: true }).first().click();
  await page.getByRole('button', { name: 'Whole box' }).click();
  await settle(page);
  const filters = page.getByRole('region', { name: 'Graph filters' });
  const lines = () => page.$$eval('svg line[data-kind]', ls => ls.map(l => ({ kind: l.dataset.kind, dim: l.dataset.dim === '1' })));
  check((await lines()).every(l => !l.dim) && !(await filters.getByText(/ of \d+ notes/).count()), 'with no filter nothing is dimmed and no count shows');
  const seq = filters.getByRole('button', { name: 'Sequence links' });
  await seq.focus(); await page.keyboard.press('Space');
  check(await seq.getAttribute('aria-pressed') === 'false', 'a link-kind chip toggles from the keyboard');
  let ls = await lines();
  check(ls.some(l => l.kind === 'seq') && ls.filter(l => l.kind === 'seq').every(l => l.dim) && ls.filter(l => l.kind !== 'seq').every(l => !l.dim), 'turning off Sequence dims only sequence lines, never removes them');
  check(await filters.getByRole('button', { name: 'Clear filters' }).isVisible(), 'an active filter offers “Clear filters”');
  await filters.getByRole('radio', { name: 'Islands' }).click();
  const nodes = () => page.$$eval('[role="button"][data-dim]', ns => ns.map(n => n.dataset.dim === '1'));
  const ns = await nodes();
  check(ns.some(x => x) && ns.some(x => !x) && (await filters.getByText(`${ns.filter(x => !x).length} of ${ns.length} notes`).isVisible()), 'Around: Islands dims the rest and counts “N of M notes”');
  await filters.getByRole('radio', { name: 'Everything' }).click();
  await filters.getByRole('button', { name: /^Without a source/ }).click();
  check((await nodes()).some(x => x), 'Show: hiding notes without a source dims them');
  await shot(page, 'graph-filters');
  await filters.getByRole('button', { name: 'Clear filters' }).click();
  check((await nodes()).every(x => !x) && (await lines()).every(l => !l.dim), '“Clear filters” brings everything back');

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
