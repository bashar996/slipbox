// Sync rules as pure functions: no Firebase here, so they can be tested on their own (model.test.mjs).
//
// Cloud layout: users/{uid}/{collection}/{docId}, one document per item, so two computers editing
// different notes never overwrite each other. Collections are the box's six arrays.
// Conflicts on the same item: notes keep the newer `edited`; other items, the latest write wins.
import { SB } from '../core.js';

export const COLLECTIONS = ['notes', 'fleeting', 'sources', 'lit', 'index', 'projects'];

// Firestore document IDs can't contain '/', so index terms are encoded. Everything else already has a safe id.
export const docId = (col, item) => (col === 'index' ? encodeURIComponent(item.term) : String(item.id));

// What we store: the item itself, minus undefined fields (Firestore rejects undefined).
export const toDoc = item => JSON.parse(JSON.stringify(item));
export const fromDoc = data => { const o = { ...data }; delete o._at; delete o._by; return o; };

// A box as { collection: { docId: item } }, the shape both sides of the sync compare.
export function toMaps(box) {
  const out = {};
  for (const col of COLLECTIONS) { out[col] = {}; for (const it of box[col] || []) out[col][docId(col, it)] = it; }
  return out;
}

const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// The writes that bring the cloud (as last seen, `shadow`) up to `box`: [{ col, id, item }] sets and [{ col, id, del: true }] deletes.
export function diff(shadow, box) {
  const now = toMaps(box), ops = [];
  for (const col of COLLECTIONS) {
    const before = shadow[col] || {}, after = now[col];
    for (const id in after) if (!before[id] || !same(before[id], after[id])) ops.push({ col, id, item: after[id] });
    for (const id in before) if (!after[id]) ops.push({ col, id, del: true });
  }
  return ops;
}

// Keeps local array order for items that exist, appends new ones, and sorts where order has meaning.
function rebuild(col, oldArr, map) {
  const seen = new Set(), out = [];
  for (const it of oldArr || []) { const id = docId(col, it); if (map[id] && !seen.has(id)) { out.push(map[id]); seen.add(id); } }
  for (const id in map) if (!seen.has(id)) out.push(map[id]);
  if (col === 'fleeting') out.sort((a, b) => (b.ts || 0) - (a.ts || 0));          // inbox: newest first
  if (col === 'index') out.sort((a, b) => a.term.localeCompare(b.term));
  if (col === 'lit') out.sort((a, b) => (+String(a.id).replace(/\D/g, '') || 0) - (+String(b.id).replace(/\D/g, '') || 0));
  return out;
}

// Applies remote document changes ([{ col, id, item } | { col, id, del }]) to a box. Notes only take a remote
// version that isn't older than the local one, so an offline edit isn't lost to a stale echo.
export function applyRemote(box, changes) {
  const maps = toMaps(box);
  let changed = false;
  for (const c of changes) {
    const m = maps[c.col]; if (!m) continue;
    if (c.del) { if (m[c.id]) { delete m[c.id]; changed = true; } continue; }
    const local = m[c.id];
    if (local && same(local, c.item)) continue;
    if (c.col === 'notes' && local && (local.edited || 0) > (c.item.edited || 0)) continue;
    m[c.id] = c.item; changed = true;
  }
  if (!changed) return box;
  const out = { ...box };
  for (const col of COLLECTIONS) out[col] = rebuild(col, box[col], maps[col]);
  return out;
}

const isEmpty = box => COLLECTIONS.every(col => !(box[col] || []).length);

// Renames a note everywhere it is referenced: links, inline [[id]] links, index entries and project outlines.
function renameNote(box, from, to) {
  const swapInline = body => (body || '').replace(/\[\[([0-9a-z]+)\]\]/g, (m, raw) => (raw === from ? `[[${to}]]` : m));   // the app's inline-link form
  return {
    ...box,
    notes: box.notes.map(n => ({ ...n, id: n.id === from ? to : n.id, body: swapInline(n.body), links: n.links.map(l => (l.to === from ? { ...l, to } : l)) })),
    index: box.index.map(e => ({ ...e, ids: e.ids.map(i => (i === from ? to : i)) })),
    projects: box.projects.map(p => ({ ...p, items: p.items.map(i => (i.t === 'n' && i.id === from ? { ...i, id: to } : i)) }))
  };
}

// The first sign-in on a computer that already has notes: combine the local box with the cloud's.
// - one side empty: take the other;
// - same item on both: notes keep the newer `edited`, other items the cloud's version;
// - two *different* notes that got the same ID on two computers (both filed behind 2a while offline):
//   the local one moves to the next free ID, so neither is lost. Returns { box, renamed: [[from, to]] }.
export function mergeFirstSync(local, cloud) {
  if (isEmpty(local)) return { box: cloud, renamed: [] };
  if (isEmpty(cloud)) return { box: local, renamed: [] };
  let mine = local;
  const renamed = [];
  const cloudNotes = Object.fromEntries((cloud.notes || []).map(n => [n.id, n]));
  for (const n of local.notes) {
    const c = cloudNotes[n.id];
    if (c && c.created !== n.created) {
      const taken = [...cloud.notes, ...mine.notes];
      const to = SB.nextChild(SB.parentOf(n.id), taken);
      mine = renameNote(mine, n.id, to);
      renamed.push([n.id, to]);
    }
  }
  const lm = toMaps(mine), cm = toMaps(cloud), out = {};
  for (const col of COLLECTIONS) {
    const merged = { ...lm[col], ...cm[col] };
    if (col === 'notes') for (const id in lm.notes) if (cm.notes[id] && (lm.notes[id].edited || 0) > (cm.notes[id].edited || 0)) merged[id] = lm.notes[id];
    out[col] = rebuild(col, [...(cloud[col] || []), ...(mine[col] || [])], merged);
  }
  return { box: out, renamed };
}

// Two notes with the same ID arriving live (a computer filed behind the same note while offline, then reconnected):
// if the remote one is a different note (different `created`), move the local one aside before applying.
export function resolveIdClash(box, changes) {
  let out = box; const renamed = [];
  for (const c of changes) {
    if (c.col !== 'notes' || c.del) continue;
    const local = out.notes.find(n => n.id === c.id);
    if (local && local.created !== c.item.created) {
      const to = SB.nextChild(SB.parentOf(c.id), [...out.notes, c.item]);
      out = renameNote(out, c.id, to);
      renamed.push([c.id, to]);
    }
  }
  return { box: out, renamed };
}
