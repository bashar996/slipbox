// Mirrors SlipboxCore's HighlightsTests.swift.
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { SB } from './core.js';
import { parseMyClippings, parseKindleNotebook, parseReadwiseExport, importHighlights, hasHighlight, pdfHighlightsFromPages } from './highlights.js';

const clippings = `\uFEFFRange: Why Generalists Triumph in a Specialized World (David Epstein)
- Your Highlight on page 112 | Location 1700-1702 | Added on Monday, 2 December 2026 21:04:11

Teams converge faster when everyone judges ideas against one shared rubric.
==========
Range: Why Generalists Triumph in a Specialized World (David Epstein)
- Your Note on page 112 | Location 1702 | Added on Monday, 2 December 2026 21:05:00

use for 1a
==========
Range: Why Generalists Triumph in a Specialized World (David Epstein)
- Your Bookmark on page 120 | Location 1800 | Added on Monday, 2 December 2026 21:06:00


==========
Thinking, Fast and Slow (Kahneman, Daniel)
- Your Highlight at location 4200-4201 | Added on Tuesday, 3 December 2026 08:00:00

Nothing in life is as important as you think it is while you are thinking about it.
==========
Range: Why Generalists Triumph in a Specialized World (David Epstein)
- Your Highlight on page 112 | Location 1700-1702 | Added on Monday, 2 December 2026 21:07:11

Teams converge faster when everyone judges ideas against one shared rubric.
==========
`;

test('My Clippings', () => {
  const books = parseMyClippings(clippings);
  assert.deepEqual(books.map(b => b.title), ['Range: Why Generalists Triumph in a Specialized World', 'Thinking, Fast and Slow']);
  assert.equal(books[0].author, 'David Epstein');
  assert.equal(books[0].highlights.length, 1);
  assert.equal(books[0].highlights[0].page, '112');
  assert.equal(books[0].highlights[0].note, 'use for 1a');
  assert.equal(books[1].highlights[0].page, '');
});

test('Kindle notebook', () => {
  const html = `<html><body><div class="bodyContainer"><div class="notebookFor">Notebook Export</div>
<div class="bookTitle">Range</div><div class="authors">David Epstein</div>
<div class="sectionHeading">Chapter 5</div>
<div class="noteHeading">Highlight(<span class="highlight_yellow">yellow</span>) - Chapter 5 &gt; Page 77 · Location 1200</div>
<div class="noteText">Breadth of experience lets you see analogies others miss.</h3>
<div class="noteHeading">Note - Chapter 5 &gt; Page 77 · Location 1200</div>
<div class="noteText">use for 1a</div>
<div class="noteHeading">Highlight(<span class="highlight_blue">blue</span>) - Page 140 · Location 2300</div>
<div class="noteText">Match quality matters more than head start &amp; speed.</div>
</div></body></html>`;
  const books = parseKindleNotebook(html);
  assert.equal(books.length, 1);
  assert.equal(books[0].title, 'Range'); assert.equal(books[0].author, 'David Epstein');
  assert.deepEqual(books[0].highlights.map(h => h.page), ['77', '140']);
  assert.equal(books[0].highlights[0].note, 'use for 1a');
  assert.equal(books[0].highlights[1].text, 'Match quality matters more than head start & speed.');
});

test('Readwise', () => {
  const { books, next } = parseReadwiseExport(`{"count": 1, "nextPageCursor": null, "results": [{"user_book_id": 1, "title": "Range", "readable_title": "Range",
"author": "David Epstein", "source": "kindle", "highlights": [
  {"id": 1, "text": "Match quality matters more than head start.", "note": "", "location": 140, "location_type": "page"},
  {"id": 2, "text": "Gone", "location": 3, "location_type": "order", "is_deleted": true},
  {"id": 3, "text": "Wicked learning environments.", "note": "see 3b", "location": 900, "location_type": "location"}]}]}`);
  assert.equal(next, null);
  assert.equal(books[0].origin, 'Readwise');
  assert.deepEqual(books[0].highlights.map(h => h.page), ['140', '']);
  assert.equal(books[0].highlights[1].note, 'see 3b');
});

test('PDF highlights: the text under each highlight, with its page and comment', () => {
  const pages = [{ number: 3, label: '12', annotations: [{ quadPoints: [100, 520, 300, 520, 100, 505, 300, 505], contents: 'key' }],
    items: [{ str: 'Rituals make', x: 100, y: 507, w: 90, h: 10 }, { str: 'critique safe.', x: 195, y: 507, w: 95, h: 10 }, { str: 'Not this line', x: 100, y: 480, w: 90, h: 10 }] }];
  const [book] = pdfHighlightsFromPages(pages, 'team-rituals');
  assert.equal(book.origin, 'PDF');
  assert.deepEqual(book.highlights, [{ text: 'Rituals make critique safe.', page: '12', note: 'key' }]);
});

test('import makes slips, one literature note, and skips duplicates', () => {
  const box = SB.SEED(), T0 = Date.now() + 60000;
  const lit = box.lit.length, sources = box.sources.length, slips = box.fleeting.length;
  const book = { title: 'Range', author: 'David Epstein', origin: 'Kindle', highlights: [
    { text: 'Teams converge faster when everyone judges ideas against one shared rubric.', page: '112', note: '' },
    { text: 'Breadth of experience lets you see analogies others miss.', page: '77', note: 'use for 1a' }] };
  assert.equal(importHighlights(box, book, book.highlights, T0 + 1000), 2);
  assert.equal(box.sources.length, sources + 1);
  assert.equal(box.lit.length, lit + 1);
  assert.equal(box.lit[box.lit.length - 1].text, '“Teams converge faster when everyone judges ideas against one shared rubric.” (p. 112)\n“Breadth of experience lets you see analogies others miss.” (p. 77)');
  assert.equal(box.fleeting.length, slips + 2);
  assert.ok(box.fleeting[0].text.startsWith('“Teams converge'));
  assert.ok(box.fleeting[1].text.endsWith('Your note: use for 1a'));
  assert.equal(box.fleeting[0].origin, 'Kindle · Range');
  assert.equal(importHighlights(box, book, book.highlights, T0 + 2000), 0);
  assert.ok(book.highlights.every(h => hasHighlight(box, h)));
  const more = { text: 'Match quality matters more than head start.', page: '140', note: '' };
  assert.equal(importHighlights(box, book, [more], T0 + 3000), 1);
  assert.equal(box.lit.length, lit + 1);
  assert.ok(box.lit[box.lit.length - 1].text.endsWith('(p. 140)'));
  assert.ok(hasHighlight(box, { text: box.lit[0].text }));
});
