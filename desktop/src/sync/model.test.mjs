// Unit tests for the sync rules. Run: node --test src/sync/
import test from 'node:test';
import assert from 'node:assert/strict';
import { SB } from '../core.js';
import { diff, applyRemote, mergeFirstSync, resolveIdClash, toMaps, docId } from './model.js';

const note = (id, extra = {}) => SB.mk({ id, title: 'Note ' + id, created: 1, edited: 1, visited: 1, ...extra });
const box = parts => ({ ...SB.EMPTY(), ...parts });

test('diff turns local changes into writes, and nothing else', () => {
  const a = box({ notes: [note('1'), note('2')], index: [{ term: 'A/B', ids: ['1'] }] });
  const shadow = toMaps(a);
  assert.deepEqual(diff(shadow, a), []);
  const b = { ...a, notes: [{ ...a.notes[0], title: 'Changed' }] };
  const ops = diff(shadow, b);
  assert.deepEqual(ops.map(o => `${o.col}/${o.id}/${o.del ? 'del' : 'set'}`), ['notes/1/set', 'notes/2/del']);
  assert.equal(docId('index', { term: 'A/B' }), 'A%2FB', 'index terms are encoded so they make valid document IDs');
});

test('applyRemote adds, updates and deletes, and keeps a newer local note', () => {
  const a = box({ notes: [note('1', { edited: 50 }), note('2')], fleeting: [{ id: 'f1', text: 'old', ts: 1 }] });
  const out = applyRemote(a, [
    { col: 'notes', id: '1', item: note('1', { title: 'stale', edited: 10 }) },
    { col: 'notes', id: '3', item: note('3') },
    { col: 'notes', id: '2', del: true },
    { col: 'fleeting', id: 'f2', item: { id: 'f2', text: 'new', ts: 2 } }
  ]);
  assert.equal(out.notes.find(n => n.id === '1').title, 'Note 1', 'a stale remote edit does not overwrite a newer local one');
  assert.deepEqual(out.notes.map(n => n.id).sort(), ['1', '3']);
  assert.deepEqual(out.fleeting.map(f => f.id), ['f2', 'f1'], 'inbox stays newest first');
  assert.equal(applyRemote(out, [{ col: 'notes', id: '3', item: note('3') }]), out, 'an echo of what we have changes nothing');
});

test('first sync: an empty side takes the other', () => {
  const sample = SB.SEED();
  assert.equal(mergeFirstSync(SB.EMPTY(), sample).box, sample);
  assert.equal(mergeFirstSync(sample, SB.EMPTY()).box, sample);
});

test('first sync merges both boxes and keeps the newer copy of a shared note', () => {
  const local = box({ notes: [note('1', { title: 'local newer', edited: 9 }), note('2')], sources: [{ id: 's1', title: 'Mine' }] });
  const cloud = box({ notes: [note('1', { title: 'cloud older', edited: 5 }), note('3')], sources: [{ id: 's2', title: 'Theirs' }] });
  const { box: out, renamed } = mergeFirstSync(local, cloud);
  assert.deepEqual(renamed, []);
  assert.deepEqual(out.notes.map(n => n.id).sort(SB.cmpId), ['1', '2', '3']);
  assert.equal(out.notes.find(n => n.id === '1').title, 'local newer');
  assert.deepEqual(out.sources.map(s => s.id).sort(), ['s1', 's2']);
});

test('two different notes filed under the same ID on two computers: neither is lost', () => {
  const local = box({
    notes: [note('2a'), note('2a3', { title: 'Filed here', created: 100, links: [{ to: '2a', reason: '' }] }), note('1', { body: 'See [[2a3]].', links: [{ to: '2a3', reason: 'why' }] })],
    index: [{ term: 'X', ids: ['2a3'] }],
    projects: [{ id: 'p', kind: 'Essay', title: 'P', items: [{ t: 'n', id: '2a3' }] }]
  });
  const cloud = box({ notes: [note('2a'), note('2a3', { title: 'Filed there', created: 200 })] });
  const { box: out, renamed } = mergeFirstSync(local, cloud);
  assert.deepEqual(renamed, [['2a3', '2a4']]);
  assert.equal(out.notes.find(n => n.id === '2a3').title, 'Filed there');
  assert.equal(out.notes.find(n => n.id === '2a4').title, 'Filed here');
  const one = out.notes.find(n => n.id === '1');
  assert.equal(one.links[0].to, '2a4', 'links follow the moved note');
  assert.equal(one.body, 'See [[2a4]].', 'inline links follow too');
  assert.deepEqual(out.index[0].ids, ['2a4']);
  assert.deepEqual(out.projects[0].items, [{ t: 'n', id: '2a4' }]);
});

test('the same clash arriving live moves the local note aside before the remote one lands', () => {
  const local = box({ notes: [note('2a'), note('2a3', { title: 'Mine', created: 100 })] });
  const change = { col: 'notes', id: '2a3', item: note('2a3', { title: 'Theirs', created: 200 }) };
  const { box: moved, renamed } = resolveIdClash(local, [change]);
  assert.deepEqual(renamed, [['2a3', '2a4']]);
  const out = applyRemote(moved, [change]);
  assert.deepEqual(out.notes.map(n => `${n.id}:${n.title}`).sort(), ['2a3:Theirs', '2a4:Mine', '2a:Note 2a']);
  assert.deepEqual(resolveIdClash(local, [{ ...change, item: note('2a3', { title: 'Edited', created: 100 }) }]).renamed, [], 'an edit of the same note is not a clash');
});

test('a link\'s type travels through sync, and an untyped link is written without one', () => {
  const box = { ...SB.EMPTY(), notes: [SB.mk({ id: '1', title: 'A', body: '', source: '', page: '', links: [{ to: '2', reason: 'r', type: 'supports' }, { to: '3', reason: '' }], ownWords: true, oneIdea: true, created: 1, edited: 1, visited: 1 })] };
  const [op] = diff(toMaps({ ...SB.EMPTY() }), box);
  assert.deepEqual(op.item.links, [{ to: '2', reason: 'r', type: 'supports' }, { to: '3', reason: '' }]);
  const back = applyRemote({ ...SB.EMPTY() }, [{ col: 'notes', id: '1', item: op.item }]);
  assert.equal(back.notes[0].links[0].type, 'supports');
});
