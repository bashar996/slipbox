// Formatting and "[[" (desktop D1). Same cases as ios/SlipboxCore/Tests/SlipboxCoreTests/FormattingTests.swift
// and InlineLinkTests.swift, so both apps read a note the same way.
import test from 'node:test';
import assert from 'node:assert/strict';
import { S, formatLine, formattedText, applyFormat, styleAt, openInlineLink, completeInlineLink, inlineLinkSuggestions, stripMarkers } from './format.js';

const seen = line => formattedText(formatLine(line), line).map(({ text, style }) => {
  const tags = [[S.bold, 'b'], [S.italic, 'i'], [S.strike, 's'], [S.mark, 'm'], [S.code, 'c'], [S.link, 'l']].filter(([b]) => style & b).map(([, t]) => t).join('');
  return tags ? `${tags}:${text}` : text;
});

test('styles nest and combine', () => {
  assert.deepEqual(seen('**bold _italic_ inside**'), ['b:bold ', 'bi:italic', 'b: inside']);
  assert.deepEqual(seen('==mark with `code`=='), ['m:mark with ', 'mc:code']);
  assert.deepEqual(seen('**see [[1a2]]**'), ['b:see ', 'bl:1a2']);
  assert.deepEqual(seen('~~*old* idea~~'), ['is:old', 's: idea']);
  assert.deepEqual(seen('***both*** and `x`'), ['bi:both', ' and ', 'c:x']);
});

test('line styles', () => {
  const q = formatLine('> **Page:** _quote_');
  assert.equal(q.kind, 'quote'); assert.equal(q.prefix, 2);
  assert.deepEqual(seen('> **Page:** _quote_'), ['b:Page:', ' ', 'i:quote']);
  assert.deepEqual([formatLine('- [ ] check ==this==').kind, formatLine('- [ ] x').done], ['task', false]);
  assert.equal(formatLine('- [x] done').done, true);
  assert.equal(formatLine('- item').kind, 'bullet');
  assert.deepEqual([formatLine('## Two').kind, formatLine('## Two').level], ['heading', 2]);
  assert.equal(formatLine('#hashtag').kind, 'plain');
  assert.equal(formatLine('-5 degrees').kind, 'plain');
});

test('plain text is left alone', () => {
  assert.deepEqual(seen('2 * 3 * 4 and snake_case_name'), ['2 * 3 * 4 and snake_case_name']);
  assert.deepEqual(seen('an **unclosed bold'), ['an **unclosed bold']);
  assert.deepEqual(seen('** not bold **'), ['** not bold **']);
  assert.deepEqual(seen('[[not an id!]]'), ['[[not an id!]]']);
  assert.deepEqual(seen(''), []);
});

test('runs cover the line in UTF-16', () => {
  const line = 'يقول **مهم** 😀 _جدا_';
  const f = formatLine(line);
  assert.equal(f.runs[0].start, 0);
  assert.equal(f.runs[f.runs.length - 1].end, line.length);
  for (let i = 1; i < f.runs.length; i++) assert.equal(f.runs[i - 1].end, f.runs[i].start);
  assert.deepEqual(seen(line), ['يقول ', 'b:مهم', ' 😀 ', 'i:جدا']);
});

test('inline commands wrap and unwrap', () => {
  const t = 'one two three';
  const w = applyFormat('bold', t, 4, 8);   // "two " keeps its space outside
  assert.deepEqual(w, { text: 'one **two** three', lo: 6, hi: 9 });
  assert.deepEqual(applyFormat('bold', w.text, w.lo, w.hi), { text: t, lo: 4, hi: 7 });
  assert.equal(applyFormat('bold', 'one **two** three', 4, 11).text, t);
  assert.deepEqual(applyFormat('highlight', 'ab', 1, 1), { text: 'a====b', lo: 3, hi: 3 });
  assert.deepEqual(applyFormat('link', 'see ', 4, 4), { text: 'see [[', lo: 6, hi: 6 });
});

test('line commands toggle every line touched', () => {
  const t = 'first\nsecond\nthird';
  const l = applyFormat('bullet', t, 2, 9);
  assert.equal(l.text, '- first\n- second\nthird');
  assert.deepEqual([l.lo, l.hi], [4, 13]);
  assert.equal(applyFormat('bullet', l.text, l.lo, l.hi).text, t);
  assert.equal(applyFormat('quote', '- first', 3, 3).text, '> first');
  assert.deepEqual(applyFormat('heading', 'x', 0, 0), { text: '# x', lo: 2, hi: 2 });
});

test('style at the caret', () => {
  const t = 'a **bold _both_** z';
  assert.equal(styleAt(6, t), S.bold);
  assert.equal(styleAt(12, t), S.bold | S.italic);
  assert.equal(styleAt(1, t), 0);
});

test('markers come out of previews, links stay', () => {
  assert.equal(stripMarkers('**Once** the _team_ narrows, see [[2a2]]\n> ==quote=='), 'Once the team narrows, see [[2a2]]\nquote');
});

// "[[" suggestions (iPhone item 5)
test('finds the [[ being typed', () => {
  assert.deepEqual(openInlineLink('see [[conv', 10), { start: 4, end: 10, query: 'conv' });
  assert.deepEqual(openInlineLink('see [[', 6), { start: 4, end: 6, query: '' });
  assert.equal(openInlineLink('see [[2a]] then', 15), null);
  assert.equal(openInlineLink('a [[b\nc', 7), null);
  assert.equal(openInlineLink('x', 1), null);
});

test('completing replaces the query and a closing ]] the editor added', () => {
  const o = openInlineLink('see [[con]] end', 9);
  assert.deepEqual(completeInlineLink('see [[con]] end', o, '2a2'), { text: 'see [[2a2]] end', caret: 11 });
  assert.deepEqual(completeInlineLink('see [[con', openInlineLink('see [[con', 9), '2'), { text: 'see [[2]]', caret: 9 });
});

test('suggestions rank by ID, then title, then body; never the note itself', () => {
  const n = (id, title, body = '', visited = 0) => ({ id, title, body, visited });
  const notes = [n('1', 'Diversity of thought', '', 5), n('2', 'Converging as a team', '', 1), n('2a2', 'Convergence needs a shared frame', '', 9), n('3b', 'Loudest framing wins', 'converge early', 3)];
  assert.deepEqual(inlineLinkSuggestions('conv', notes, '1'), ['2', '2a2', '3b']);
  assert.deepEqual(inlineLinkSuggestions('2', notes, '1'), ['2', '2a2']);
  assert.deepEqual(inlineLinkSuggestions('', notes, '2a2'), ['1', '3b', '2']);
});
