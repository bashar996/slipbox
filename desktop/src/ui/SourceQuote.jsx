import React from 'react';
import { sx } from '../sx.js';

// Lamplight source quote (Dec 19): a raised card with a hairline, a coral “ above the text, the text in
// Newsreader 16/1.42, and the source under a hairline as a book symbol plus secondary text. No fill
// colour, no left border. Same in light (on the warm paper) and dark.
export const BookIcon = ({ size = 14 }) => (
  <svg aria-hidden="true" width={size} height={size} viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.3" strokeLinejoin="round" style={{ flex: 'none' }}>
    <path d="M8 3.6C6.7 2.7 4.8 2.3 2.5 2.4v9.9c2.3-.1 4.2.3 5.5 1.2 1.3-.9 3.2-1.3 5.5-1.2V2.4C11.2 2.3 9.3 2.7 8 3.6Z" /><path d="M8 3.6v9.9" />
  </svg>
);

export function SourceCitation({ source, page }) {
  if (!source) return null;
  return (
    <div style={sx('display:flex;gap:8px;align-items:center;flex-wrap:wrap;font-size:13px;color:var(--muted)')}>
      <BookIcon /><span><span className="sr-only">Source: </span>{source.author}{source.author ? ', ' : ''}<i>{source.title}</i>{source.year ? ` (${source.year})` : ''}{page || ''}</span>
    </div>
  );
}

export function SourceQuote({ text, source, page }) {
  return (
    <figure style={sx('margin:0;background:var(--card);border:1px solid var(--rule);border-radius:14px;padding:14px 18px 16px;display:flex;flex-direction:column;gap:6px')}>
      <span aria-hidden="true" style={sx("font:500 34px/1 'Newsreader';color:var(--accent);height:18px")}>“</span>
      <blockquote style={sx("margin:0;font:400 16px/1.42 'Newsreader';color:var(--ink);overflow-wrap:anywhere;white-space:pre-wrap")}>{text}</blockquote>
      {source && <figcaption style={sx('border-top:1px solid var(--rule);padding-top:10px;margin-top:6px')}><SourceCitation source={source} page={page} /></figcaption>}
    </figure>
  );
}
