// Graph filters (D8): what the graph shows at full strength; everything else is dimmed, never removed, so
// the shape of the box stays readable. A port of SlipboxCore's GraphFilter / applyGraphFilter.
import { SB } from './core.js';

// Edge kinds: each link type, links without a type, and the sequence (Folgezettel).
export const EDGE_KINDS = ['supports', 'contradicts', 'extends', 'example', 'untyped', 'seq'];
export const defaultFilter = () => ({ withSource: true, withoutSource: true, edges: EDGE_KINDS.slice(), around: { kind: 'everything' } });
export const isActive = f => !(f.withSource && f.withoutSource && EDGE_KINDS.every(k => f.edges.includes(k)) && f.around.kind === 'everything');
export const edgeKind = e => e.type === 'seq' ? 'seq' : e.linkType || 'untyped';

// graph: buildGraph's result. Returns { nodes: Set of IDs, edges: Set of indexes into graph.edges }.
export function applyGraphFilter(f, graph, notes, projects = []) {
  const byId = {}; notes.forEach(n => { byId[n.id] = n; });
  const onGraph = Object.keys(graph.pos);
  let around;
  const a = f.around || { kind: 'everything' };
  if (a.kind === 'islands') around = new Set(onGraph.filter(id => graph.island(id)));
  else if (a.kind === 'project') { const p = projects.find(x => x.id === a.id); around = new Set(p ? p.items.filter(it => it.t === 'n').map(it => it.id) : []); }
  else if (a.kind === 'note') {
    // Computed over every edge, whatever the edge filter, so "2 steps" means 2 steps in the box.
    const full = SB.buildGraph(notes, 'whole', null, 1), adj = {};
    full.edges.forEach(e => { (adj[e.a] = adj[e.a] || new Set()).add(e.b); (adj[e.b] = adj[e.b] || new Set()).add(e.a); });
    const reached = new Set(byId[a.id] ? [a.id] : []); let frontier = new Set(reached);
    for (let i = 0; i < Math.max(0, a.steps); i++) { const next = new Set(); frontier.forEach(id => (adj[id] || []).forEach(j => { if (!reached.has(j)) next.add(j); })); next.forEach(j => reached.add(j)); frontier = next; }
    around = reached;
  } else around = new Set(onGraph);
  const nodes = new Set(onGraph.filter(id => around.has(id) && byId[id] && ((byId[id].source || '').trim() ? f.withSource : f.withoutSource)));
  const edges = new Set();
  graph.edges.forEach((e, i) => { if (nodes.has(e.a) && nodes.has(e.b) && f.edges.includes(edgeKind(e))) edges.add(i); });
  return { nodes, edges };
}
