import React from 'react';

// The app's icons: one family on a 24-point grid, one line weight, round ends, drawn to sit beside the
// iPhone app's SF Symbols. They replace typed characters (▱ ▤ ¶ § ◎ ⌕), which each came from a different
// font, so their size and weight never matched. Icons are decoration: the button or row carries the name.
const P = {
  compose: 'M12 4.5H7A2.5 2.5 0 0 0 4.5 7v10A2.5 2.5 0 0 0 7 19.5h10a2.5 2.5 0 0 0 2.5-2.5v-5M10 14l.6-2.8L18 3.9a1.5 1.5 0 0 1 2.1 2.1l-7.3 7.4z',
  pencil: 'M5 19l1-4L16.5 4.5a1.8 1.8 0 0 1 2.6 0l.4.4a1.8 1.8 0 0 1 0 2.6L9 18z',
  tray: 'M3.5 13.5l2.7-7A2 2 0 0 1 8 5.2h8a2 2 0 0 1 1.8 1.3l2.7 7M3.5 13.5V17a2 2 0 0 0 2 2h13a2 2 0 0 0 2-2v-3.5h-5a3.5 3.5 0 0 1-7 0z',
  box: 'M4 10V7.5A1.5 1.5 0 0 1 5.5 6h13A1.5 1.5 0 0 1 20 7.5V10M7 6V3.5h10V6M3.5 10h17v8a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2zM10 14.5h4',
  review: 'M12 3.5a8.5 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17zM8.2 12.3l2.7 2.7 5-5.8',
  library: 'M4 4.5h4v15H4zM8 4.5h4v15H8zM13 5.7l3.8-1 3.7 14.3-3.8 1z',
  search: 'M10.5 4a6.5 6.5 0 1 0 0 13 6.5 6.5 0 0 0 0-13zM15.5 15.5L20.5 20.5',
  graph: 'M7.5 7.5l3.5 8M16.5 7.5l-3.5 8M8.5 6h7M6 3.8a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4zM18 3.8a2.2 2.2 0 1 0 0 4.4 2.2 2.2 0 0 0 0-4.4zM12 15.5a2.3 2.3 0 1 0 0 4.6 2.3 2.3 0 0 0 0-4.6z',
  quote: 'M5 5h14v11H10l-4 3.5V16H5z',
  book: 'M12 6.5C10 5 7 4.5 3.5 4.7v13.5c3.5-.2 6.5.3 8.5 1.8 2-1.5 5-2 8.5-1.8V4.7C17 4.5 14 5 12 6.5zM12 6.5V20',
  hash: 'M9.5 4L7.5 20M16.5 4l-2 16M4.5 9h15.5M4 15h15.5',
  doc: 'M6 3.5h8l4.5 4.5v12.5H6zM14 3.5V8h4.5M9 12.5h6M9 16h6',
  shuffle: 'M3.5 7h3c5 0 6 10 11 10h3M3.5 17h3c2 0 3.3-1.5 4.4-3.3M13 10.2C14.2 8.4 15.5 7 17.5 7h3M18 4.5L20.5 7 18 9.5M18 14.5l2.5 2.5-2.5 2.5',
  plus: 'M12 5v14M5 12h14',
  up: 'M12 20V4M5.5 10.5L12 4l6.5 6.5',
  down: 'M12 4v16M5.5 13.5L12 20l6.5-6.5',
  turn: 'M6 4v6a4 4 0 0 0 4 4h9M15 10l4 4-4 4',
  chevron: 'M9 5l7 7-7 7',
  chevronDown: 'M5 9l7 7 7-7',
  mic: 'M12 3.5a3 3 0 0 1 3 3v5a3 3 0 0 1-6 0v-5a3 3 0 0 1 3-3zM6 11.5a6 6 0 0 0 12 0M12 17.5v3',
  globe: 'M12 3.5a8.5 8.5 0 1 0 0 17 8.5 8.5 0 0 0 0-17zM3.5 12h17M12 3.5c5 5 5 12 0 17M12 3.5c-5 5-5 12 0 17',
  swap: 'M4 8h15M15.5 4.5L19 8l-3.5 3.5M20 16H5M8.5 12.5L5 16l3.5 3.5',
  chevronUp: 'M5 15l7-7 7 7',
  close: 'M6 6l12 12M18 6L6 18',
  collapse: 'M4.5 5.5h15v13h-15zM9.5 5.5v13M16 9.5L13.5 12l2.5 2.5',
  menu: 'M4 7h16M4 12h16M4 17h16',
  bolt: 'M13 3.5L5.5 13.5H11L10.5 20.5L18.5 10H13z',
  phone: 'M8 3.5h8a1.5 1.5 0 0 1 1.5 1.5v14a1.5 1.5 0 0 1-1.5 1.5H8A1.5 1.5 0 0 1 6.5 19V5A1.5 1.5 0 0 1 8 3.5zM11 17.5h2',
  note: 'M5 4.5h14v15H5zM8.5 9h7M8.5 12.5h7M8.5 16h4',
  desktop: 'M4 5h16v11H4zM9 20h6M12 16v4',
  file: 'M6 3.5h8l4.5 4.5v12.5H6zM14 3.5V8h4.5'
};

export function Icon({ n, s = 16, w = 1.8 }) {
  return <svg aria-hidden="true" data-icon={n} width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={w} strokeLinecap="round" strokeLinejoin="round" style={{ flex: 'none', display: 'block' }}><path d={P[n]} /></svg>;
}
