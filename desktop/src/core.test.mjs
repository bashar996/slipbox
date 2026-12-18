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
