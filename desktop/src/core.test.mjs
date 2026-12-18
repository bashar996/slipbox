// The optional Link on a source. Same cases as ios/SlipboxCore/Tests/SlipboxCoreTests/SourceLinkTests.swift.
import test from 'node:test';
import assert from 'node:assert/strict';
import { SB } from './core.js';

test('accepts and tidies web addresses', () => {
  const ok = {
    '': null, '   ': null,
    'https://example.com/a?b=1': 'https://example.com/a?b=1',
    ' example.com ': 'https://example.com',
    'www.example.org/book': 'https://www.example.org/book',
    'http://example.com:8080/x': 'http://example.com:8080/x',
    'example.com:8080/x': 'https://example.com:8080/x',
    '10.1145/3290605.3300233': 'https://doi.org/10.1145/3290605.3300233',
    'doi: 10.1000/xyz': 'https://doi.org/10.1000/xyz',
  };
  for (const [k, v] of Object.entries(ok)) assert.equal(SB.normalizeLink(k), v, k);
});

test('refuses what is not a web address', () => {
  for (const bad of ['hello', 'javascript:alert(1)', 'file:///etc/passwd', 'ftp://example.com', 'two words.com', 'https://user@evil.com', 'mailto:a@b.co'])
    assert.equal(SB.normalizeLink(bad), false, bad);
});

test('label is the host', () => {
  assert.equal(SB.linkLabel('https://www.example.org/book'), 'example.org');
  assert.equal(SB.linkLabel('https://doi.org/10.1000/xyz'), 'doi.org');
});

// Link types (build list item 4). Same cases as ios/SlipboxCore/Tests/SlipboxCoreTests/LinkTypeTests.swift.
const lnote = (id, links = []) => SB.mk({ id, title: 'Note ' + id, body: '', source: '', page: '', links, ownWords: true, oneIdea: true, created: 1, edited: 1, visited: 1 });

test('old links stay untyped; known types survive an import; unknown ones are dropped', () => {
  const d = SB.migrate({ notes: [{ id: '1', links: [{ to: '2', reason: 'r' }, { to: '3', reason: '', type: 'contradicts' }, { to: '4', type: 'refutes' }] }] });
  assert.deepEqual(d.notes[0].links, [{ to: '2', reason: 'r' }, { to: '3', reason: '', type: 'contradicts' }, { to: '4', reason: '' }]);
  assert.equal('type' in d.notes[0].links[0], false);
});

test('graph edges carry the pair\'s type, and a reason on either side makes the edge strong', () => {
  const g = SB.buildGraph([lnote('1', [{ to: '2', reason: '' }]), lnote('2', [{ to: '1', reason: 'why', type: 'example' }])], 'whole', null, 1);
  const e = g.edges.find(x => x.type === 'link');
  assert.equal(e.linkType, 'example');
  assert.equal(e.weak, false);
});

test('a contradiction stays open until a note links to both sides', () => {
  const notes = [lnote('2a1', [{ to: '3b', reason: 'which holds?', type: 'contradicts' }]), lnote('3b', [{ to: '2a1', reason: '', type: 'contradicts' }]), lnote('4')];
  assert.deepEqual(SB.openContradictions(notes), [{ from: '2a1', to: '3b', reason: 'which holds?' }]);
  assert.equal(SB.buildReview(notes, []).contradictions.length, 1);
  notes[2].links = [{ to: '2a1', reason: '' }, { to: '3b', reason: '' }];
  assert.deepEqual(SB.openContradictions(notes), []);
});
