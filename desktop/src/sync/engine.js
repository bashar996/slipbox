// Firebase sign-in and sync. The local file stays the app's own copy; this keeps it in step with
// Firestore (users/{uid}/{collection}/{id}) so every computer signed in to the same account sees the same box.
import { initializeApp } from 'firebase/app';
import {
  initializeAuth, indexedDBLocalPersistence, browserLocalPersistence, connectAuthEmulator, onAuthStateChanged,
  createUserWithEmailAndPassword, signInWithEmailAndPassword, sendPasswordResetEmail,
  sendSignInLinkToEmail, isSignInWithEmailLink, signInWithEmailLink,
  GoogleAuthProvider, signInWithCredential, signOut
} from 'firebase/auth';
import {
  initializeFirestore, persistentLocalCache, persistentSingleTabManager, connectFirestoreEmulator,
  collection, doc, getDocs, getDocsFromServer, onSnapshot, writeBatch, waitForPendingWrites
} from 'firebase/firestore';
import { firebaseConfig, googleDesktopClient, EMAIL_LINK_PORT } from './config.js';
import { COLLECTIONS, toMaps, diff, applyRemote, mergeFirstSync, resolveIdClash, toDoc, fromDoc } from './model.js';

const bridge = () => (typeof window !== 'undefined' && window.slipbox) || null;
const EMULATOR = (bridge() && bridge().firebaseEmulator) || '';   // set only by the test harness
const CONFIG = EMULATOR ? { apiKey: 'demo-key', authDomain: 'demo-slipbox.firebaseapp.com', projectId: 'demo-slipbox', appId: 'demo' } : firebaseConfig;
const EMAIL_KEY = 'slipbox.emailForSignIn';
const shadowKey = uid => `slipbox.sync.shadow.${uid}`;

export const syncConfigured = !!CONFIG.apiKey;
export const googleConfigured = !!(EMULATOR || googleDesktopClient.clientId);

// Firebase's error codes, in the app's voice.
const MESSAGES = {
  'auth/invalid-email': 'That doesn\'t look like an email address.',
  'auth/missing-password': 'Enter your password.',
  'auth/weak-password': 'Use at least 6 characters for the password.',
  'auth/email-already-in-use': 'There\'s already an account with this email. Sign in instead.',
  'auth/invalid-credential': 'That email and password don\'t match.',
  'auth/wrong-password': 'That email and password don\'t match.',
  'auth/user-not-found': 'There\'s no account with this email yet. Create one instead.',
  'auth/too-many-requests': 'Too many tries. Wait a minute and try again.',
  'auth/network-request-failed': 'Can\'t reach the sync service. Check your connection.',
  'auth/invalid-action-code': 'That sign-in link has expired or was already used. Send a new one.',
  'auth/expired-action-code': 'That sign-in link has expired. Send a new one.',
  'auth/operation-not-allowed': 'This way of signing in isn\'t switched on for the Firebase project yet (FIREBASE.md, step 3).',
  'auth/account-exists-with-different-credential': 'This email already signs in another way. Use that, then you can add Google later.'
};
export const friendly = e => MESSAGES[e && e.code] || (e && e.message) || 'Something went wrong.';

export class Sync {
  // getBox(): the app's current box; setBox(box, notices): replace it with a synced one; onState(patch): status for the UI.
  constructor({ getBox, setBox, onState }) {
    this.getBox = getBox; this.setBox = setBox; this.onState = onState;
    this.user = null; this.shadow = null; this.unsubs = []; this._t = null; this.ready = false;
  }

  start() {
    if (!syncConfigured || this.app) return;
    this.app = initializeApp(CONFIG);
    this.auth = initializeAuth(this.app, { persistence: [indexedDBLocalPersistence, browserLocalPersistence] });
    this.db = initializeFirestore(this.app, { localCache: persistentLocalCache({ tabManager: persistentSingleTabManager() }) });
    if (EMULATOR) {
      connectAuthEmulator(this.auth, `http://${EMULATOR}:9099`, { disableWarnings: true });
      connectFirestoreEmulator(this.db, EMULATOR, 8080);
    }
    this.onOnline = () => this.status();
    window.addEventListener('online', this.onOnline); window.addEventListener('offline', this.onOnline);
    const b = bridge();
    if (b && b.onEmailLink) this._offLink = b.onEmailLink(url => this.completeEmailLink(url).catch(e => this.onState({ error: friendly(e) })));
    // Keep listening for the email link across restarts while one is outstanding.
    if (localStorage.getItem(EMAIL_KEY) && b && b.listenEmailLink) b.listenEmailLink(EMAIL_LINK_PORT);
    onAuthStateChanged(this.auth, user => {
      this.onState({ user: user ? describe(user) : null, checked: true });
      if (user && (!this.user || this.user.uid !== user.uid)) this.attach(user).catch(e => this.onState({ status: 'error', error: friendly(e) }));
      if (!user) this.detach();
    });
  }

  // --- signing in -----------------------------------------------------------
  signUp(email, password) { return createUserWithEmailAndPassword(this.auth, email.trim(), password); }
  signIn(email, password) { return signInWithEmailAndPassword(this.auth, email.trim(), password); }
  resetPassword(email) { return sendPasswordResetEmail(this.auth, email.trim()); }

  // The link in the email opens http://localhost:<port>/email-link on this computer, where Slipbox is listening.
  async sendEmailLink(email) {
    const b = bridge();
    if (b && b.listenEmailLink) { const r = await b.listenEmailLink(EMAIL_LINK_PORT); if (!r.ok) throw new Error(r.error); }
    await sendSignInLinkToEmail(this.auth, email.trim(), { url: `http://localhost:${EMAIL_LINK_PORT}/email-link`, handleCodeInApp: true });
    localStorage.setItem(EMAIL_KEY, email.trim());
  }
  async completeEmailLink(url, emailHint) {
    if (!isSignInWithEmailLink(this.auth, url)) throw Object.assign(new Error(), { code: 'auth/invalid-action-code' });
    const email = (emailHint || localStorage.getItem(EMAIL_KEY) || '').trim();
    if (!email) throw new Error('Type the email you sent the link to, then try again.');
    await signInWithEmailLink(this.auth, email, url);
    localStorage.removeItem(EMAIL_KEY);
    const b = bridge(); if (b && b.stopEmailLink) b.stopEmailLink();
  }
  pendingEmail() { return localStorage.getItem(EMAIL_KEY) || ''; }
  cancelEmailLink() { localStorage.removeItem(EMAIL_KEY); const b = bridge(); if (b && b.stopEmailLink) b.stopEmailLink(); }

  // Google: the system browser does the sign-in (Google doesn't allow it inside apps); main hands back an ID token.
  async google() {
    const id = EMULATOR ? 'emulator-client' : googleDesktopClient.clientId;
    const r = await bridge().googleSignIn(id, googleDesktopClient.clientSecret);
    if (!r.ok) throw new Error(r.error || 'Google sign-in didn\'t finish.');
    await signInWithCredential(this.auth, GoogleAuthProvider.credential(r.idToken));
  }

  async signOut() { this.detach(); await signOut(this.auth); }

  // --- syncing --------------------------------------------------------------
  async attach(user) {
    this.detach();
    this.user = user; this.ready = false;
    this.onState({ status: 'syncing', error: '' });
    const cloud = await this.fetchAll(user.uid);
    const base = loadShadow(user.uid), local = this.getBox();
    let box, renamed = [];
    if (!base) {
      // First time this account syncs on this computer: combine, keeping a copy of the box as it was.
      ({ box, renamed } = mergeFirstSync(local, cloud));
      if (box !== local && box !== cloud && bridge() && bridge().snapshotBox) bridge().snapshotBox(JSON.stringify({ app: 'slipbox', version: 2, d: local }));
    } else {
      // Three-way: what changed in the cloud since we last agreed, applied on top of what changed here.
      const remote = diff(base, cloud);
      ({ box, renamed } = resolveIdClash(local, remote.filter(o => !o.del)));
      box = applyRemote(box, remote);
    }
    this.shadow = toMaps(cloud);
    if (box !== local) this.setBox(box, renamed);
    this.ready = true;
    await this.push(box);
    this.listen(user.uid);
  }

  detach() {
    this.unsubs.forEach(u => u()); this.unsubs = [];
    clearTimeout(this._t); this.user = null; this.shadow = null; this.ready = false;
    this.onState({ status: 'off' });
  }

  async fetchAll(uid) {
    const out = {};
    for (const col of COLLECTIONS) {
      const ref = collection(this.db, 'users', uid, col);
      let snap; try { snap = await getDocsFromServer(ref); } catch (e) { snap = await getDocs(ref); }   // offline: the local cache
      out[col] = snap.docs.map(d => fromDoc(d.data()));
    }
    return out;
  }

  listen(uid) {
    for (const col of COLLECTIONS) {
      this.unsubs.push(onSnapshot(collection(this.db, 'users', uid, col), snap => {
        // Our own writes come back first as pending; only the changes made elsewhere matter here.
        const changes = snap.docChanges().filter(c => !c.doc.metadata.hasPendingWrites).map(c =>
          c.type === 'removed' ? { col, id: c.doc.id, del: true } : { col, id: c.doc.id, item: fromDoc(c.doc.data()) });
        if (!changes.length || !this.shadow) return;
        for (const c of changes) { if (c.del) delete this.shadow[col][c.id]; else this.shadow[col][c.id] = c.item; }
        const { box: moved, renamed } = resolveIdClash(this.getBox(), changes.filter(c => !c.del));
        const box = applyRemote(moved, changes);
        saveShadow(uid, this.shadow);
        if (box !== this.getBox()) this.setBox(box, renamed);
        this.status();
      }, e => this.onState({ status: 'error', error: friendly(e) })));
    }
  }

  // Called after every local change (debounced by the caller).
  async push(box) {
    if (!this.user || !this.ready || !this.shadow) return;
    const ops = diff(this.shadow, box);
    if (!ops.length) return this.status();
    const uid = this.user.uid;
    for (let i = 0; i < ops.length; i += 400) {   // Firestore allows 500 writes per batch
      const batch = writeBatch(this.db);
      for (const o of ops.slice(i, i + 400)) {
        const ref = doc(this.db, 'users', uid, o.col, o.id);
        if (o.del) batch.delete(ref); else batch.set(ref, toDoc(o.item));
      }
      batch.commit().catch(e => this.onState({ status: 'error', error: friendly(e) }));
    }
    this.shadow = toMaps(box);
    saveShadow(uid, this.shadow);
    this.onState({ status: navigator.onLine ? 'syncing' : 'offline' });
    waitForPendingWrites(this.db).then(() => { if (this.user && this.user.uid === uid) this.status(); }, () => {});
  }
  schedule(box) { clearTimeout(this._t); this._t = setTimeout(() => this.push(box), 300); }

  status() { if (this.user) this.onState({ status: navigator.onLine ? 'synced' : 'offline', at: Date.now() }); }
}

function describe(u) {
  const p = (u.providerData[0] || {}).providerId || 'password';
  return { uid: u.uid, email: u.email || '', name: u.displayName || '', provider: p === 'google.com' ? 'google' : 'email' };
}
function loadShadow(uid) { try { return JSON.parse(localStorage.getItem(shadowKey(uid)) || 'null'); } catch (e) { return null; } }
function saveShadow(uid, shadow) { try { localStorage.setItem(shadowKey(uid), JSON.stringify(shadow)); } catch (e) {} }
