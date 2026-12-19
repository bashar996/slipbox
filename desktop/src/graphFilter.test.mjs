// Mirrors SlipboxCore's GraphFilterTests.swift.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { SB } from './core.js';
import { applyGraphFilter, defaultFilter, isActive, edgeKind } from './graphFilter.js';

const box = SB.SEED(), notes = box.notes.filter(n => !n.deleted), graph = SB.buildGraph(notes, 'whole', null, 1);

test('the default filter keeps everything', () => {
  const r = applyGraphFilter(defaultFilter(), graph, notes, box.projects);
  assert.deepEqual([...r.nodes].sort(), Object.keys(graph.pos).sort());
  assert.equal(r.edges.size, graph.edges.length);
  assert.ok(!isActive(defaultFilter()));
});

test('around a note counts steps', () => {
  const f = defaultFilter();
  f.around = { kind: 'note', id: '2a1', steps: 1 };
  const one = applyGraphFilter(f, graph, notes).nodes;
  f.around = { kind: 'note', id: '2a1', steps: 2 };
  const two = applyGraphFilter(f, graph, notes).nodes;
  assert.ok(one.has('2a1') && one.has('2a'));
  assert.ok([...one].every(id => two.has(id)) && two.size > one.size);
  assert.ok(isActive(f));
});

test('edge kinds and sources', () => {
  let f = defaultFilter(); f.edges = ['seq'];
  const r = applyGraphFilter(f, graph, notes);
  assert.ok([...r.edges].every(i => edgeKind(graph.edges[i]) === 'seq'));
  f = defaultFilter(); f.withSource = false;
  assert.ok([...applyGraphFilter(f, graph, notes).nodes].every(id => !notes.find(n => n.id === id).source));
});

test('islands and projects', () => {
  const f = defaultFilter(); f.around = { kind: 'islands' };
  assert.deepEqual([...applyGraphFilter(f, graph, notes).nodes].sort(), Object.keys(graph.pos).filter(id => graph.island(id)).sort());
  const p = { id: 'p', kind: 'Essay', title: '', items: [{ t: 'n', id: '1a' }, { t: 'b', text: '' }, { t: 'n', id: '2a' }] };
  f.around = { kind: 'project', id: 'p' };
  assert.deepEqual([...applyGraphFilter(f, graph, notes, [p]).nodes].sort(), ['1a', '2a']);
});
