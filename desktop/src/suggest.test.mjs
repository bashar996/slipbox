// Mirrors SlipboxCore's SuggestTests.swift.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { SB } from './core.js';
import { stem, wordBag, suggestLinks, notRelatedKey } from './suggest.js';

const note = (id, title, body = '', links = []) => SB.mk({ id, title, body, links: links.map(to => ({ to, reason: 'r' })) });

test('stems meet and stop words don’t', () => {
  assert.equal(stem('framings'), 'framing');
  assert.equal(stem('theories'), 'theory');
  assert.equal(stem('process'), 'process');
  assert.equal(stem('والتفكير'), 'تفكير');
  assert.ok(!wordBag(note('1', 'The and of it')).words.has('the'));
});

test('shared phrases rank first and linked notes are skipped', () => {
  const notes = [
    note('1', 'Teams need a shared frame', 'Without a shared frame convergence turns into friction.'),
    note('2', 'Judging needs a shared frame', 'Convergence asks for a shared frame to judge by.'),
    note('3', 'Open critique', 'In open critique, the loudest framing wins.'),
    note('4', 'Gardening', 'Tomatoes like warm soil.'),
    note('5', 'Linked already', 'A shared frame and convergence again.', ['1']),
    note('1a', 'Child shares a frame', 'Shared frame, convergence.')
  ].concat(['Bread rises slowly', 'Rivers carve canyons', 'Chess openings matter', 'Bees dance directions', 'Glass is a liquid myth', 'Violins need humidity'].map((t, i) => note('9' + i, t)));
  const s = suggestLinks('1', notes);
  assert.equal(s[0].id, '2');
  assert.equal(s[0].shared[0], 'shared frame');
  assert.ok(!s.some(x => ['4', '5', '1a'].includes(x.id)));
  assert.ok(suggestLinks('1', notes, new Set([notRelatedKey('2', '1')])).every(x => x.id !== '2'));
});

test('the sample box offers something for a linked note', () => {
  const s = suggestLinks('2a1', SB.SEED().notes.filter(n => !n.deleted));
  assert.ok(s.length > 0);
  assert.ok(s.every(x => x.strength >= 1 && x.strength <= 3 && x.shared.length));
});
