// The design writes every style inline as a CSS string. sx() turns those strings into React
// style objects (cached), so the markup can keep the design's exact values.
const cache = new Map();

export function sx(css) {
  let o = cache.get(css);
  if (o) return o;
  o = {};
  // Split on ';' outside parentheses (gradients, calc and rgba contain commas, not semicolons, but be safe).
  let depth = 0, start = 0;
  const parts = [];
  for (let i = 0; i < css.length; i++) {
    const c = css[i];
    if (c === '(') depth++;
    else if (c === ')') depth--;
    else if (c === ';' && depth === 0) { parts.push(css.slice(start, i)); start = i + 1; }
  }
  parts.push(css.slice(start));
  for (const p of parts) {
    const k = p.indexOf(':');
    if (k < 0) continue;
    const prop = p.slice(0, k).trim(), val = p.slice(k + 1).trim();
    if (!prop || val === '') continue;
    const key = prop.startsWith('--') ? prop : prop.replace(/^-webkit-/, 'Webkit-').replace(/-([a-z])/g, (_, ch) => ch.toUpperCase());
    o[key] = val;
  }
  if (cache.size > 4000) cache.clear();
  cache.set(css, o);
  return o;
}
