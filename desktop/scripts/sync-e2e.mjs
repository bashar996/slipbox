// End-to-end sync test: two copies of the built app ("A" and "B", separate data folders) signed in to the
// same account, syncing through the Firebase emulators. Covers all three sign-in methods and the security rules.
// Run: npm run test:sync   (starts the emulators; needs Java and firebase-tools; on headless Linux, under xvfb-run)
import { _electron } from 'playwright-core';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import http from 'node:http';
import electronPath from 'electron';

const PROJECT = 'demo-slipbox', AUTH = 'http://127.0.0.1:9099', STORE = 'http://127.0.0.1:8080';
const shots = process.env.SHOTS;
const errors = [];
let step = 0;

// A stand-in for Google's sign-in page and token endpoint: redirects straight back, then returns an
// unsigned ID token, which the Auth emulator accepts.
const google = http.createServer((req, res) => {
  const u = new URL(req.url, 'http://x');
  if (u.pathname === '/auth') { res.writeHead(302, { Location: `${u.searchParams.get('redirect_uri')}/?code=test-code&state=${u.searchParams.get('state')}` }); return res.end(); }
  if (u.pathname === '/token') { res.writeHead(200, { 'Content-Type': 'application/json' }); return res.end(JSON.stringify({ id_token: JSON.stringify({ sub: 'google-ada', email: 'ada@gmail.com', email_verified: true, name: 'Ada' }) })); }
  res.writeHead(404); res.end();
});
await new Promise(r => google.listen(0, '127.0.0.1', r));
const gport = google.address().port;

async function launch(name) {
  const dir = path.join(os.tmpdir(), `slipbox-sync-${name}-${process.pid}`);
  fs.mkdirSync(dir, { recursive: true });
  const app = await _electron.launch({
    executablePath: electronPath, args: ['.', ...(process.getuid && process.getuid() === 0 ? ['--no-sandbox'] : [])],
    env: { ...process.env, SLIPBOX_DATA_DIR: dir, SLIPBOX_FIREBASE_EMULATOR: '127.0.0.1', SLIPBOX_OAUTH_FETCH: '1',
      SLIPBOX_OAUTH_AUTH_URL: `http://127.0.0.1:${gport}/auth`, SLIPBOX_OAUTH_TOKEN_URL: `http://127.0.0.1:${gport}/token` }
  });
  const page = await app.firstWindow();
  page.on('pageerror', e => errors.push(`${name}: ${e}`));
  // A failed sign-in (tested on purpose) is a 400 from Firebase, which the browser logs as a failed resource.
  page.on('console', m => { if (m.type() === 'error' && !/Failed to load resource: .* 400/.test(m.text())) errors.push(`${name}: ${m.text()}`); });
  await page.setViewportSize({ width: 1400, height: 900 }).catch(() => {});
  await page.waitForLoadState('domcontentloaded');
  return { app, page, dir, name };
}
const shot = async (p, label) => { if (shots) { fs.mkdirSync(shots, { recursive: true }); await p.page.screenshot({ path: path.join(shots, `${String(++step).padStart(2, '0')}-${p.name}-${label}.png`) }); } };
const check = (cond, msg) => { if (!cond) throw new Error('FAILED: ' + msg); console.log('ok -', msg); };
const fileBox = p => { try { return JSON.parse(fs.readFileSync(path.join(p.dir, 'slipbox.json'), 'utf8')).d; } catch (e) { return null; } };
async function until(fn, msg, ms = 15000) {
  const end = Date.now() + ms;
  while (Date.now() < end) { try { if (await fn()) return check(true, msg); } catch (e) {} await new Promise(r => setTimeout(r, 250)); }
  check(false, msg);
}
async function openSettings(p) {
  if (await p.page.getByText('Method coaching').isVisible().catch(() => false)) return;
  await p.page.locator('aside button', { hasText: '⋯' }).click();
  await p.page.getByText('Settings & data').click();
  await p.page.getByText('Account & sync').waitFor();
}
const closeSettings = p => p.page.keyboard.press('Escape');
const signedInAs = (p, email) => p.page.getByText(email, { exact: true }).first().isVisible();
async function passwordSignIn(p, email, pw, create) {
  await openSettings(p);
  await p.page.getByText('Use a password instead').click();
  await p.page.getByLabel('Email').fill(email);
  await p.page.getByLabel('Password').fill(pw);
  await p.page.getByRole('button', { name: create ? 'Create account' : 'Sign in', exact: true }).click();
  await until(() => signedInAs(p, email), `${p.name} signed in as ${email} with a password`);
}

let A, B;
try {
  A = await launch('A');
  await A.page.getByText('Your slip-box is empty').waitFor();
  await openSettings(A);
  await shot(A, 'signed-out');

  // Errors read in the app's voice
  await A.page.getByText('Use a password instead').click();
  await A.page.getByLabel('Email').fill('ada@example.com');
  await A.page.getByLabel('Password').fill('nope12');
  await A.page.getByRole('button', { name: 'Sign in', exact: true }).click();
  await until(() => A.page.getByRole('alert').filter({ hasText: /no account with this email|don't match/ }).isVisible(), 'a wrong sign-in shows a plain-language error');
  await A.page.getByText('Email me a link instead').click();
  await closeSettings(A);

  // 1. A creates an account, loads the sample box, and it uploads
  await passwordSignIn(A, 'ada@example.com', 'secret-123', true);
  await shot(A, 'signed-in');
  await A.page.getByRole('button', { name: 'Load the sample slip-box' }).click();
  await A.page.getByRole('heading', { name: /Cognitive diversity pays off/ }).waitFor();
  const uid = (await (await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email: 'ada@example.com', password: 'secret-123', returnSecureToken: true }) })).json()).localId;
  const cloudNotes = async () => ((await (await fetch(`${STORE}/v1/projects/${PROJECT}/databases/(default)/documents/users/${uid}/notes?pageSize=300`, { headers: { Authorization: 'Bearer owner' } })).json()).documents || []).length;
  await until(async () => (await cloudNotes()) === 16, 'the sample box (16 notes) is in Firestore, one document per note');

  // 2. B signs in to the same account and receives the box
  B = await launch('B');
  await B.page.getByText('Your slip-box is empty').waitFor();
  await passwordSignIn(B, 'ada@example.com', 'secret-123', false);
  await until(() => (fileBox(B)?.notes || []).length === 16 && fileBox(B).fleeting.length === 7, 'B receives all 16 notes and 7 slips');
  await closeSettings(B);

  // 3. Edits flow both ways, live
  await A.page.getByRole('heading', { name: /Cognitive diversity pays off/ }).click();
  const title = A.page.getByPlaceholder('State the idea as a claim');
  await title.fill('Edited on computer A');
  await A.page.getByRole('button', { name: 'Done' }).click();
  await until(() => fileBox(B).notes.find(n => n.id === '2a1').title === 'Edited on computer A', 'an edit on A reaches B');
  await until(() => B.page.getByText('Edited on computer A').first().isVisible(), 'B shows it without a restart');
  await B.page.keyboard.press('n');
  await B.page.getByPlaceholder('What just occurred to you?').fill('A thought captured on B');
  await B.page.getByRole('button', { name: 'Save to inbox' }).click();
  await until(() => fileBox(A).fleeting[0].text === 'A thought captured on B', 'a slip captured on B reaches A, at the top of the inbox');
  await A.page.getByRole('button', { name: 'Delete' }).click();
  await A.page.getByRole('button', { name: 'Delete note' }).click();
  await until(() => fileBox(B).notes.find(n => n.id === '2a1').deleted === true, 'a delete on A reaches B (the ID stays reserved)');
  await A.page.getByRole('button', { name: 'Undo' }).click();
  await until(() => !fileBox(B).notes.find(n => n.id === '2a1').deleted, 'Undo on A reaches B too');
  await shot(B, 'synced');

  // 4. Changes made while B is closed arrive when it reopens
  await B.app.close();
  await A.page.keyboard.press('n');
  await A.page.getByPlaceholder('What just occurred to you?').fill('Written while B was closed');
  await A.page.getByRole('button', { name: 'Save to inbox' }).click();
  B = await launch('B');
  await until(() => fileBox(B).fleeting.some(f => f.text === 'Written while B was closed'), 'B catches up on reopening, still signed in');
  check(fileBox(B).fleeting.some(f => f.text === 'A thought captured on B'), 'and keeps what it had');

  // 5. Email link: B signs out, asks for a link, and the link (opened in a browser) signs it in
  await openSettings(B);
  await B.page.getByRole('button', { name: 'Sign out' }).click();
  await B.page.getByText('Signed out. Your notes stay on this computer.').waitFor();
  check((fileBox(B).notes || []).length === 16, 'signing out keeps the notes on the computer');
  await B.page.getByLabel('Email').fill('ada@example.com');
  await B.page.getByRole('button', { name: 'Email me a sign-in link' }).click();
  await B.page.getByText('Check your inbox').waitFor();
  await shot(B, 'link-sent');
  const codes = (await (await fetch(`${AUTH}/emulator/v1/projects/${PROJECT}/oobCodes`)).json()).oobCodes.filter(c => c.requestType === 'EMAIL_SIGNIN' && c.email === 'ada@example.com');
  const code = codes[codes.length - 1].oobCode;
  // What Firebase's link page does after the click: forward to our continue URL with the code.
  const r = await fetch(`http://localhost:47835/email-link?apiKey=demo-key&oobCode=${code}&mode=signIn&lang=en`);
  check(r.ok && (await r.text()).includes('Go back to Slipbox'), 'the link opens a "go back to Slipbox" page in the browser');
  await until(() => signedInAs(B, 'ada@example.com'), 'the email link signs B in');
  await closeSettings(B);

  // 6. Google: A signs out and continues with Google: a different account, which starts with A's box
  await openSettings(A);
  await A.page.getByRole('button', { name: 'Sign out' }).click();
  await A.page.getByRole('button', { name: 'Continue with Google' }).click();
  await until(() => signedInAs(A, 'ada@gmail.com'), 'Continue with Google signs A in (system-browser flow with PKCE)');
  check(await A.page.getByText(/Signed in with Google/).isVisible(), 'Settings says it was Google');
  await shot(A, 'google');

  // 7. Security rules: one person can't read another's notes
  const tokenB = (await (await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email: 'eve@example.com', password: 'secret-123', returnSecureToken: true }) })).json()).idToken;
  const peek = await fetch(`${STORE}/v1/projects/${PROJECT}/databases/(default)/documents/users/${uid}/notes`, { headers: { Authorization: `Bearer ${tokenB}` } });
  check(peek.status === 403, `another account is refused (HTTP ${peek.status})`);

  check(errors.length === 0, 'no console errors' + (errors.length ? ': ' + errors.join(' | ') : ''));
  console.log('\nAll sync checks passed.');
} catch (e) {
  console.error(e.message);
  if (errors.length) console.error('Console errors:', errors);
  for (const p of [A, B]) if (p) await shot(p, 'failure').catch(() => {});
  process.exitCode = 1;
} finally {
  for (const p of [A, B]) if (p) { await p.app.close().catch(() => {}); fs.rmSync(p.dir, { recursive: true, force: true }); }
  google.close();
}
