// How each optional link type looks, shared by the side panel, the link sheet, the map and the graph.
// Colour and line style both carry the type, so it never rests on colour alone (HIG, colour blindness).
export const LT = {
  supports: { label: 'Supports', color: 'var(--green)', rgb: 'var(--green-rgb)', dash: '', line: 'solid' },
  contradicts: { label: 'Contradicts', color: 'var(--accent)', rgb: 'var(--accent-rgb)', dash: '5 4', line: 'dashed' },
  extends: { label: 'Extends', color: 'var(--gold)', rgb: 'var(--gold-rgb)', dash: '1.5 3.5', line: 'dotted' },
  example: { label: 'Example', color: 'var(--blue)', rgb: 'var(--blue-rgb)', dash: '', line: 'solid' }
};
export const LT_ORDER = ['supports', 'contradicts', 'extends', 'example'];
export const ltLabel = t => (LT[t] ? LT[t].label : 'No type');
// The drag payload for a note. text/plain carries a [[link]] so dropping into the editor writes one.
export const NOTE_MIME = 'application/x-slipbox-note';
export const dragNote = (e, id) => { e.dataTransfer.setData(NOTE_MIME, id); e.dataTransfer.setData('text/plain', `[[${id}]]`); e.dataTransfer.effectAllowed = 'link'; };
export const hasNote = e => Array.from(e.dataTransfer.types || []).includes(NOTE_MIME);
