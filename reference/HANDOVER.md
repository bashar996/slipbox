# Slipbox for iPhone Duo: native iOS handover

Nov 27, 2026 · @Bashar Nebeaa

## 1. Goal and scope

Build Slipbox as a native SwiftUI app for iPhone, designed first for iPhone Duo, that matches the working prototype view for view. One codebase, one layout that adapts by size class: compact width is the Duo cover display and every other iPhone, regular width is the Duo inner display.

This document is written for Claude Code. Read it with the reference pack beside it (section 2). Where this document and the prototype's logic disagree, the prototype's logic wins.

**In the first version**

- All ten views: Capture, Inbox, Process a slip, Note, Connections, Review, Graph, Literature notes, Sources, Index, Projects.
- Search, Settings, Split note, delete with undo, confirmation dialogs, toasts.
- Light and dark appearance, English and Arabic with right-to-left layout.
- Local persistence on the device.
- JSON backup and restore in the web app's format, and Markdown export.
- Dictation on the capture screen.

**Not in the first version**

- Accounts and server sync. The prototype only simulates them (section 10).
- iPad, Mac, widgets, share extension, Apple Watch.

**Toolchain.** Xcode 27.1 and the iOS 27.1 SDK. Apple's developer talk says apps built with the 27.1 SDK extend to the screen edge on the inner display and get vertical toolbar buttons, and that Xcode 27.1 is needed for the Duo simulator ([Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461/)).

## 2. Reference pack

The pack is a zip that travels with this document. Put it in the repository under `reference/` and do not ship it in the app.

| File | What it is | Use it for |
| --- | --- | --- |
| `prototype/Prototype.dc.html` | The working prototype: markup plus one `Component` class holding state, handlers and view models | Behaviour, copy, empty states, validation messages |
| `logic/slipbox-core.js` | Pure functions and the sample data | Port to Swift function by function (section 5) |
| `logic/slipbox-i18n.js` | English to Arabic dictionary and pattern rules | The String Catalog (section 9) |
| `design/tokens.json` | Colours for both themes, type scale, spacing, radii, shadows, blur | Asset catalog colours and the type scale (section 8) |
| `design/colors_and_type.css`, `design/bundle.css` | The exact CSS behind every `sb-*` component class | Measurements when a screen render is unclear |
| `design/README.md` | The Smart Notes design system's own rules. Accessibility.md, in the same folder, lists the measured contrast pairs | Voice, do and don't |
| `screens/` | Renders of the ten designed screens (in designed/) and of the prototype in four poses, light, dark and Arabic (in prototype/) | The target look |

**Which source wins**

1. Behaviour and wording: the prototype's logic.
2. Look: the screen renders and the tokens.
3. Bars, tabs, sheets and anything the system provides: Apple's guidance wins over the prototype. The prototype draws its own side strip and tab bar because it is HTML. Do not rebuild them; use `TabView`, toolbars and `NavigationSplitView` and let the system place them.

The prototype's JavaScript is plain and readable. `renderVals()` builds one view model per view: `vNote`, `vInbox`, `vReview`, `vGraph`, `vLit`, `vMisc` (sources, index, projects, capture) and `vOverlays` (search, split, confirm, settings, toast). Each maps cleanly to one SwiftUI view plus an observable model.

## 3. The product in one page

Slipbox is a slip-box (Zettelkasten) built on Sönke Ahrens' *How to Take Smart Notes*. The app coaches the method: capture, elaborate, connect, then write from what you already have.

| Object | What it is | How the UI marks it |
| --- | --- | --- |
| Fleeting slip | A quick reminder, to be processed within a day or two | Yellow paper slip |
| Source | A book, paper, article, report, talk or podcast | Italic serif title, `SRC` badge |
| Literature note | A short note on a source, in the reader's own words, with the page | Blue ID such as `L-12` |
| Permanent note | One idea, in full sentences, with a permanent Luhmann ID | Rust ID such as `2a1` |
| Index entry | A keyword that points to one or two entry notes | Chip |
| Project | An ordered draft of notes and bridge text | Outline plus draft |

**The five tabs**

| Tab | Holds | Badge |
| --- | --- | --- |
| Capture | The slip pad, dictation, recent slips, jump back in | None |
| Inbox | Fleeting slips and the three-step processing flow | Number of slips, yellow |
| Box | The open note, the sequence, connections, and the graph when opened from a note | None |
| Review | Four maintenance queues plus notes not seen in a while | Total to tend to, rust |
| Library | Literature notes, Sources, Index, Graph, Projects, Settings | None |

Search is a toolbar button on every screen, not a tab.

**Voice.** A calm coach: short second-person sentences with the method built in, sentence case, no exclamation marks, no emoji. Buttons name the result, for example "File as 2a3". Copy every string from the prototype as written.

## 4. Data model

Six collections make up a slip-box. Keep the field names below in the JSON coding keys so backups move between the web app and the iOS app unchanged.

| Type | Fields | Notes |
| --- | --- | --- |
| `Note` | `id`, `title`, `body`, `source`, `page`, `links: [{to, reason}]`, `ownWords`, `oneIdea`, `created`, `edited`, `visited`, `deleted?`, `deletedAt?`, `prompt?` | `source` is a `Source.id` or empty. `body` may hold inline links written `[[2a]]`. Times are milliseconds since 1970. `prompt` exists only while answering a thinking prompt and is removed when editing ends. |
| `Fleeting` | `id`, `text`, `origin`, `ts` | `id` is `f` plus a timestamp. `origin` is a label such as `Mobile`, `Mobile · voice`, `Web clip`, `Literature note`. |
| `Source` | `id`, `author`, `year`, `title`, `kind` | `kind` is one of Book, Paper, Article, Report, Talk, Podcast. `year` is a string and may be empty. |
| `LitNote` | `id`, `src`, `text`, `page` | `id` is `L-` plus the next number. |
| `IndexEntry` | `term`, `ids: [noteId]` | Terms are unique after folding (section 5) and kept sorted. |
| `Project` | `id`, `kind`, `title`, `items` | `items` is an ordered list of `{t: "n", id}` (a note) or `{t: "b", text}` (a bridge). `kind` is one of Essay, Article, Talk, Workshop, Thesis chapter, Book chapter. |

Preferences sit outside the box: coaching level (`strong`, `light`, `off`), appearance (`system`, `light`, `dark`) and language (`en`, `ar`).

**Luhmann IDs**

An ID alternates number and letter segments: `1`, `1a`, `1a1`, `1a1a`. It never changes once given.

- Valid IDs match `^\d+([a-z]+\d+)*[a-z]*$`.
- The parent of an ID is the ID without its last segment. The parent of `1` is the empty root.
- The next child of a parent ending in a number is a letter (`a` to `z`, then `aa`). The next child of a parent ending in a letter, or of the root, is a number.
- Deleted notes count when choosing the next child, so an ID is never reused.
- Sorting compares segment by segment: numbers numerically, letters as base 26, and a shorter ID before its descendants.

**Deleting.** A deleted note stays in the store with `deleted: true` and its ID reserved. Links to it show as struck through with "The note this pointed to was deleted." Undo clears the flag. One exception: a note with no title, body or links is removed outright when the user navigates away from it.

**Backup file.** `{ "app": "slipbox", "version": 2, "exportedAt": ISO date, "d": { notes, fleeting, sources, lit, index, projects } }`. On import, reject a file with no `notes` array, any invalid note ID, or two notes sharing an ID, with the prototype's messages. Then normalise as `migrate()` does and ask before replacing the box.

## 5. Domain rules

These rules are the product. Port them as a pure Swift module (`SlipboxCore`) with no UI imports, and test it before building any screen. Each rule names the function in `logic/slipbox-core.js` or the method in the prototype script that is its reference. "Live notes" below means notes that are not deleted.

**Text matching (`fold`, `toId`, `digits`)**

- `digits` turns Arabic-Indic and Persian digits into Latin digits.
- `fold` is used for every search and duplicate check: apply `digits`, normalise to NFC, lowercase, strip Arabic diacritics and tatweel, unify alef forms to bare alef, alef maqsura to ya, ta marbuta to ha, hamza-on-waw to waw and hamza-on-ya to ya.
- `toId` cleans typed IDs: apply `digits`, lowercase, remove spaces.

**Capture**

- Saving trims the text. Empty text closes without saving.
- A new slip goes to the top of the inbox with origin `Mobile`, or `Mobile · voice` when any of it was dictated. The prototype always writes Mobile; the voice label follows the seed data and is new behaviour for the native app.
- Toast: "Saved to inbox. Process it within a day or two."
- A slip four or more days old is labelled "going stale" in accent colour.

**Processing a slip into a permanent note (`vInbox`)**

Filing is allowed only when all of these hold:

1. The title is not empty and the body is longer than 20 characters after trimming.
2. A place in the sequence is chosen: an existing note to continue from, or "Start a new line of thought".
3. If the box already has live notes, at least one link is attached. The very first note needs none.
4. The note is not a copy of the slip. It counts as a copy when the folded slip text (minus a leading `From L-n:`) is longer than 12 characters and the folded body contains it, or the folded title equals it.

The status line shows the first unmet condition, in this order: "Rephrase before filing.", "Start with a one-line claim.", "Explain it in a few sentences.", "Choose where it goes in the sequence.", "Link it to at least one note." When everything is met it reads "Ready to file.", or "Ready, though a link without a reason is easy to forget." if any link has no reason.

Placement candidates are the first 8 live notes in ID order, or the first 9 matches when the filter has text (match on ID prefix, folded title or folded body), followed always by the "Start a new line of thought" row ("Your first note" in an empty box). Each candidate shows the ID the new note would get.

Filing creates the note with `ownWords: true` and `oneIdea: false`, removes the slip, opens the note, and shows "Filed as 2a3." with a "Next slip (n)" action when slips remain. Discarding removes the slip with an Undo that restores it at the same position.

**The five checks on a note (`vNote`)**

| Check | Passes when | Who sets it |
| --- | --- | --- |
| Written in your own words | `ownWords` is true | The user ticks it |
| One idea only | `oneIdea` is true | The user ticks it, or Split sets it |
| Linked to at least one note | At least one link points to a live note | Computed |
| Every link says why | At least one live link exists and every live link has a reason | Computed |
| Reachable from the index | The note or one of its ancestors is in an index entry (`reachable`) | Computed |

Coaching level controls visibility: `strong` shows the checklist and the thinking prompt, `light` shows the checklist only, `off` shows neither. The five prompts are in `PROMPTS`. Answering one creates the next child note carrying the prompt text.

**Links**

- A link is directed and has a reason. Backlinks are derived, never stored.
- When editing ends, every `[[id]]` in the body (pattern `LINK_RE`, cleaned with `toId`) that names another live note and is not linked yet is added as a link with an empty reason. The title is trimmed and `prompt` is removed.
- A link whose target is deleted renders struck through as "Deleted note". If the ID never existed it reads "Missing note".

**Split (`openSplit`, `doSplit`)**

The sheet pre-fills "stays here" with every paragraph but the last and "moves out" with the last paragraph. It needs a title for the new note and non-empty moved text. The new note is the next child of the original, copies its source, page and `ownWords`, has `oneIdea: true`, and links back with the reason "Split from 2a.". The original also gets `oneIdea: true`.

**Delete (`askDelete`, `doDelete`)**

The confirmation states how many notes follow it in the sequence and how many link to it, then: "The ID 2a stays reserved so the sequence never shifts; links to it will show as deleted." After deleting, open the parent if it is live, otherwise the first live note. The toast offers Undo.

**Review (`buildReview`)**

| Queue | Contains | Shown at most |
| --- | --- | --- |
| Links without a reason | Links to live notes with an empty reason. A row stays visible while the user types its reason, until they leave Review. | 6 |
| Islands | Notes with no link to a live note and no link from one | 5 |
| Not reachable from the index | Notes failing the fifth check | 5 |
| Unchecked | Notes where `ownWords` or `oneIdea` is false | 5 |
| Worth another look | The three notes opened longest ago | 3 |

The header count is the sum of the first four queues at full length, not the capped length. Longer queues end with "+ n more".

**Graph (`buildGraph`)**

- Sequence edges join a note to its parent. Link edges are undirected and merged per pair. A link edge is weak (dashed) only when every link between the pair lacks a reason.
- Local mode centres the current note with depth 1 or 2. Whole mode groups notes by their first number.
- A node is an island when it has no live link in either direction.
- Keep the edge and node counts exactly. Node positions in the prototype are a reference layout, not a requirement (section 12).

**Literature notes and sources (`vLit`, `vMisc`)**

- A literature note needs a source and 1 to 600 characters. The counter reads "n / 280" and turns accent above 280.
- Warnings, first match wins: over 280 characters; looks like a quote (starts with a quotation mark, or has a quoted run of 40 or more characters); no page given.
- "Develop" creates a slip "From L-21: text" with origin `Literature note` and opens it in processing with the source pre-filled.
- A source needs a title. Year, if given, is 3 or 4 digits. An empty author becomes "Unknown". Title plus author must be unique, ignoring case.
- Removing a source deletes its literature notes and clears the citation on notes that used it. The confirmation states both counts.

**Index**

- A new term is rejected if its folded form already exists: "“term” is already an entry."
- An entry with more than four live notes shows: "More than four notes here. Point to one entry note and let it link the rest."
- Removing an entry that has notes asks first and warns that notes may become unreachable.

**Projects (`vMisc`, `connected`, `projectMarkdown`)**

- Two notes are connected when either links to the other, one is an ancestor of the other, or they share a parent.
- Walking the outline in order, a gap row "Nothing connects 1a2 and 2a yet." appears between two consecutive notes that are not connected and have no bridge between them. "Add bridge" inserts an empty bridge at that spot.
- The meta line reads "6 notes · \~412 words · 1 gap to bridge". Words count note bodies and bridge text.
- A deleted note in an outline shows as a removable placeholder.
- Markdown export: title, then each live note as a heading and body, bridges as paragraphs, inline links rewritten as `(2a)`, and a References list of the sources cited.

**Search (`vOverlays`)**

- Empty query: the five most recently opened notes.
- With a query (folded): rank exact ID, then ID prefix, then title match, then body match; ties in ID order; at most 8 notes. Body matches show a snippet around the hit.
- Then up to 3 each of sources (title and author), literature notes and index terms.

## 6. Layout system

**The one rule.** Build with the system containers and let iOS place the bars. The prototype draws its own 72 pt control strip on the right edge because a web page has to imitate what iOS does on this device. The native app must not draw that strip. It declares tabs and toolbar items, and the system moves them to the trailing hardware edge on the outer display and the open inner display, and back to horizontal bars in inner portrait. Apple's guidance for the device says not to override bar placement.

**Postures**

| Posture | Size class (h / v) | What the user sees | Prototype pose |
| --- | --- | --- | --- |
| Closed, outer display | compact / regular | One page at a time. Controls on a vertical strip at the right edge. | `cover` |
| Open flat, landscape | regular / regular | Two pages side by side. Controls on the right-edge strip. | `open` |
| Partly folded like a book | regular / regular | Two equal pages, one each side of the fold. | `book` |
| Open portrait, flat or propped as a tabletop | regular / regular | Focus on the top half, context and controls on the bottom half, horizontal tab bar. | `table` |

Drive layout from `horizontalSizeClass` and the reserved-region APIs only. Never read screen size, never hard-code the fold position, and do not use `UIScreen.main`. The inner display ignores the app's supported-orientation list, so every screen must work in both inner orientations.

**Two pages**

Every screen is made of two pages. Page A is context: where you are, what surrounds it, what to pick. Page B is focus: the thing being read or written. This is the idea that makes the fold feel native, the same split a paper notebook has.

- Regular width: both pages show, A on the leading side and B on the trailing side. Use `NavigationSplitView` with two columns and let the system size the columns. When the device is partly folded the system makes the two panes equal and puts the divider on the fold.
- Compact width: one page shows. The table says which one comes first and how the other is reached.

| Tab | Page A (context) | Page B (focus) | Compact behaviour |
| --- | --- | --- | --- |
| Capture | Inbox status with "Process", three most recent slips, "Jump back in" to the last opened note | The capture field, dictate and save | B on top, A scrolls beneath it on the same page |
| Inbox | The slip list. While processing: the slip being processed and step 2, "Which note does this follow?" | Empty state, or the processing form: step 1 title and body, step 3 links, the new ID and File | The list first. Picking a slip pushes one scrolling page: slip, step 1, step 2, step 3, File |
| Box | A segmented control: Sequence (the tree of all notes) or Connections (links, backlinks, index entries, projects) | The note, with the checklist and prompt beneath it | The note first. Sequence and Connections are pushed pages reached from the toolbar |
| Review | Summary, intro, and the queue names with counts, which filter page B | The queues | One scrolling page: intro, then every queue. No filter |
| Library | Three groups: Reading (Literature notes, Sources), Finding (Index, Graph), Writing (Projects). Settings and data at the bottom | The chosen section | The list first, each section pushed |

Inside Library, Projects reuses the pattern one level down: page A is the outline of the open project (notes, bridges and gaps as short rows), page B is the draft itself. A "Projects" link at the top of the outline returns to the project list.

**Tabs**

Five tabs in this order, plus search: Capture, Inbox, Box, Review, Library. Use `TabView` with the `Tab` API and a search-role tab or toolbar search, whichever the SDK places on the strip beside the tabs. Inbox carries a badge with the slip count. Review carries a badge with the review total. Do not opt into sidebar placement: the app has five destinations and the strip holds them.

Graph is not a tab. It opens from a note (the Box tab stays selected) or from Library (the Library tab stays selected), and Back returns to where it was opened from.

**Toolbar items**

Declare these as toolbar items on each screen. On this device the system stacks them on the strip above the tabs, so order matters: first item is nearest the top. Give Edit and Back the highest visibility priority so they survive when space runs out, and let the rest collapse into the system overflow menu.

| Screen | Regular | Compact |
| --- | --- | --- |
| Note | Edit or Done, Focus (open flat only), See in graph, More (Split note, Delete) | Sequence, Edit or Done, Connections with a count badge, More |
| Processing a slip | Previous slip, Next slip | Back, Previous slip, Next slip |
| Graph | Back, Centre on a random note | Same |
| Project | Export as Markdown, More (Copy Markdown, Add bridge, Delete project) | Back, Export, More |
| Everything else | None beyond the system back button | Same |

Search is available on every screen.

**The fold**

- Nothing interactive, and no line of reading text, sits on the fold. Query the reserved regions (`ReservedRegion` in SwiftUI, `UIViewReservedRegion` in UIKit) for the fold and both cameras and keep content out of them.
- Book posture: the split view's divider is the fold. No custom work beyond not fighting it.
- Tabletop: page B takes the upper half and page A the lower half. On Capture this means the text you are writing stands upright on the top half while Speak, Save and recent slips sit on the bottom half under your thumbs. Build Capture with the system arrangement container if it does this for you (section 12), otherwise place the two halves from the fold's reserved region.
- Graph: the canvas may run under the fold, but lay nodes out inside the region that excludes it, and keep the selected-note card entirely on one side.
- Sheets, alerts and toasts appear on one side of the fold, never across it. System sheets already do this. The toast is custom, so position it from the reserved region.

**Focus mode.** Open flat only. Page A hides and the note takes the full width with wider margins and larger type. The same toolbar button leaves it. It turns off when the posture changes.

**Right to left.** Pages swap sides in Arabic: A on the right, B on the left. The control strip does not move. It follows the hardware and stays on the right edge in both directions. Use leading and trailing everywhere, and never mirror the strip.

**Corners and safe areas.** Safe areas on this device are asymmetric. Use `ConcentricRectangle` for any panel that touches a display corner so its radius follows the hardware, and never pad by fixed insets to dodge the cameras.

**Prototype measurements, for reference only**

Apple has not published point sizes for the device. The prototype assumes 466 x 678 pt for the outer display and 951 x 669 pt for the inner display in landscape. Inside those it uses a 72 pt strip, a 320 pt page A when open flat, 440 pt and 379 pt panes either side of a 50 pt fold gap in book posture, and a 406 pt top half above a 104 pt gap in tabletop. Use these to understand proportion and density. Do not copy them into code.

## 7. Screen specifications

Each screen lists what it holds, its states and the renders to match. Renders are in `screens/designed/` (the ten designed screens) and `screens/prototype/` (the running prototype; `d-` is dark, `ar-` is Arabic). All copy is in the prototype and the dictionary. Use it word for word.

**Capture** · `Cover-Capture.png`, `Tabletop-Capture.png`, `c-capture.png`, `o-capture.png`

- Greeting by time of day (morning before 12, afternoon before 18, then evening) with the save status beside it.
- Heading "What just occurred to you?" over a large serif field with the placeholder "Don't polish it. Just catch it." The keyboard opens when the tab is selected from the tab bar, not on launch.
- Two buttons: "Speak" (toggles to "Listening… tap to stop", accent while listening) and "Save to inbox" (disabled while empty).
- Context page: a row with the inbox count and "Process", the three most recent slips with their age, and "Jump back in" with the last opened note.
- States: empty field, typing, listening, microphone or speech permission denied (explain and offer to open Settings), saved (toast, field clears, focus stays for the next thought).

**Inbox and processing** · `Cover-Inbox.png`, `Open-Process.png`, `c-process.png`, `f-table-inbox.png`

- List: yellow slips, newest first, each with its text, origin and age. Stale slips show the age in accent.
- Intro line: "Fleeting notes are reminders, not knowledge. Process each within a day or two, or let it go."
- Processing: "Processing 2 of 5", the slip quoted, then three numbered steps. The step number fills when its condition is met.
  1. "What's the idea, in your own words?" Title field ("State it as a claim") and body field. An inline warning appears when the text copies the slip.
  2. "Which note does this follow?" Filter field and candidate cards reading "after 2a · becomes 2a3".
  3. "What else does it connect to, and why?" Linked notes, each with a reason field ("Why is this link interesting?"), and a picker to add one.
- Footer: the status line from section 5, "Discard: not useful", and the primary button "File as 2a3".
- States: empty inbox ("Inbox zero." and "Go read something. Capture is one tap away."), nothing selected in regular width ("Pick a slip to process it."), first note ever (step 3 replaced by a reassurance line), blocked, ready.
- The draft of a slip being processed must survive leaving the tab, a posture change and the app going to the background.

**Box: the note** · `Cover-Note.png`, `Open-Note.png`, `Book-Note.png`, `d-edit.png`, `d-focus.png`

- Reading: breadcrumb of ancestor IDs, "n/5 · Permanent · Edited 3 h ago", the ID in mono, the title in serif, body paragraphs with inline links as tappable ID chips, the source line, then the checklist card and the prompt card.
- A line "2 links without a reason" appears under the body when that is true, and opens Connections.
- Editing: the same layout with the title and body as text editors, a source picker ("No source: my own thinking") and a page field. Typing `[[` should offer note completion; the prototype only parses on Done.
- Sequence page: the full tree indented by depth with the current note marked, "Random", and "+ Continue the thought as 2a2". It scrolls to the current note when shown.
- Connections page: In the sequence (parent, children, next sibling), Links out with editable reasons, Backlinks with their reasons ("Nothing points here yet." when empty), Index entries with an add picker, Used in (projects) with an add picker.
- States: empty box (a three-step welcome: catch a thought, read with a pen in hand, write permanent note 1), untitled note, note with deleted links, focus mode.

**Split and delete** · `d-split.png`, `d-confirm.png`

Split is a sheet with two text areas, side by side when there is room and stacked in compact width and book posture, a title field for the new note, and the new ID shown before confirming. Delete is a system confirmation with the wording from section 5.

**Review** · `o-review.png`

- Summary "6 things to tend to" or "Nothing to tend to".
- Each queue is a group with inline actions, so most upkeep happens without leaving the screen: type a reason into a link row, pick a note to link an island to, pick an index entry for an unreachable note, tick "own words" or "one idea" or open Split.
- "Worth another look" lists three notes with "Last opened 2 months ago", plus a random-note button.
- States: no notes yet, all clean, filtered to one queue (regular width only).

**Graph** · `Open-Graph.png`, `o-graph-sel.png`, `c-graph.png`, `b-graph.png`

- Controls: "Around this note" or "Whole box", and around a note a depth of "1 step" or "2 steps".
- Nodes are circles labelled with the ID. Titles show only for the centre and its first ring at 1 step in regular width, and for a node the user picks. The centre note is larger and filled ink, the selected node is filled accent, and islands have a dashed outline.
- Three edge styles: solid ink for sequence, dashed accent for a link with a reason, dotted accent for a link without one.
- Tapping a node selects it and fills the card: ID, title, excerpt, "3 links out · 2 in", "Open note" and "Center here". In regular width the card also holds the legend and the list of islands.
- Draw with `Canvas`, and support pinch to zoom and drag to pan. Every node must also be reachable as an accessibility element in ID order.
- States: empty box, single note, whole box.

**Library** · `Cover-Library.png`, `o-lib.png`, `o-lit.png`, `o-sources.png`, `o-index.png`

- Literature notes: a composer on top (source picker, text, page, the "n / 280" counter and warnings), then saved notes grouped by source, each with "Develop".
- Sources: an add form (title, author, year, kind) with inline errors, then rows showing "Author · 2017 · 3 lit · 2 cited". Tapping a row opens Literature notes with that source selected. Swipe to remove, with confirmation.
- Index: an add-term field, then each term with its notes as chips that open the note and can be unpinned.
- Settings and data sits at the bottom of the Library list (section 10).

**Projects** · `Open-Project.png`, `o-projects.png`, `c-draft.png`

- Project list with kind, title and note count, and a field to start a new one.
- The draft: editable title, kind picker, the meta line, then the items in order. Notes show their title and body read-only with move up, move down and remove. Bridges are editable text in the user's voice, visually distinct from notes. Gap rows carry "Add bridge".
- Use drag to reorder in addition to the move buttons.
- An "Add a note" picker and "+ Bridge" at the end. Export as Markdown through the share sheet.

**Search** · `c-search.png`, `d-search-open.png`

Results grouped under Recent, Notes, Sources, Literature and Index, following the ranking in section 5. Each note row shows the ID, the title and a snippet for body matches. Use the system search presentation for the posture rather than the prototype's floating palette.

## 8. Visual design

Slipbox looks like a warm writing desk: paper grounds, ink text, one rust accent, yellow slips. The interface stays quiet so reading and writing can be loud. `design/README.md` holds the full rules and `design/tokens.json` every value. This section says how to carry them into iOS.

**Colour**

Create every token as a named colour in the asset catalog with light and dark values. The ones that carry the identity:

| Token | Light | Dark | Used for |
| --- | --- | --- | --- |
| `bg` | `#EDE8DE` | `#151412` | Window background |
| `paper` | `#F3EFE6` | `#1B1916` | Text on ink fills |
| `surface` | `#FFFFFF` | `#2B2825` | Fields, selected cards, text on accent fills |
| `card` | `#FBF9F4` | `#2A2724` | Graph nodes |
| `ink` | `#1F1D1A` | `#ECE6DA` | Primary text, primary button |
| `ink-3` | `#4A463F` | `#C8C1B3` | Secondary controls and labels |
| `ink-4` | `#5E5A52` | `#B3AC9F` | Supporting copy, metadata |
| `muted` | `#6B665D` | `#A39C8F` | Small labels, counts, placeholders |
| `faint` | `#8F897E` | `#7E786D` | Decorative marks only, never text |
| `rule` | `#DDD6C8` | `#3A3630` | Field and card borders |
| `accent` | `#B23A22` | `#E8795C` | The current thing and the thing that needs you |
| `accent-ink` | `#8C2B17` | `#F29A80` | Accent text on tinted grounds |
| `hl` | `#F2E3A6` | `#4F4421` | Selected slip, inbox counts |
| slip | `#F7EDC4` at 85% | `#4E4424` at 85% | Fleeting slips |
| `blue` on `blue-bg` | `#2F4A63` on `#DCE4EC` | `#9FBAD3` on `#243039` | Literature and sources |
| `green` | `#5E8C6A` | `#86B892` | Done and saved marks |
| `gold` | `#C9A227` | `#D6B44C` | Waiting marks, bridge borders |

Rules that must survive the port:

- One accent. Rust marks the open note's ID, the selected node, a link without a reason and destructive actions. Set it as the app's tint so system controls pick it up, and do not add a second emphasis colour.
- Text on a rust fill uses `surface`, which is near-black in dark. White on the dark accent fails contrast at 2.87:1.
- Colour never carries status alone. There is always a word, a count or a pattern beside it.
- On a highlighted slip, small text is `ink-3`.

**Material**

- The window background is `bg` with the three soft colour blobs from the tokens behind everything. They are the only gradients in the product.
- Page B is the main reading surface: the `paper-rgb` colour at 86% with a one-point light hairline. Page A is the quieter side surface: `paper-rgb-2` at 55%.
- Build these with the token colours and their opacities, not with the system materials, which are neutral grey and cool the palette.
- Leave the tab strip, toolbars, sheets and menus in the system's own glass. Do not apply the system glass effect to content panels. The system reserves it for the control layer, and that separation is what makes the strip read as hardware-adjacent chrome.
- In dark, separate surfaces with the hairline border rather than shadow.

**Type**

Three families, one job each. Bundle the fonts in the app. All five are published under the SIL Open Font License; confirm the licence files ship with the build.

| Family | Job | Arabic companion |
| --- | --- | --- |
| Newsreader | Anything you read or write | Noto Naskh Arabic |
| Hanken Grotesk | Anything you operate | IBM Plex Sans Arabic |
| JetBrains Mono | Anything you identify: IDs, counts, metadata | None. IDs stay Latin |

The web chrome sizes of 12.5 to 13.5 are too small for touch. Use this scale, each style tied to a Dynamic Type text style so it grows with the user's setting:

| Style | Font | Size / line | Scales with |
| --- | --- | --- | --- |
| Note title | Newsreader Medium | 26 / 30 compact and book, 30 / 35 open, 34 / 38 focus | `.title` |
| View title | Newsreader Medium | 26 compact, 28 regular | `.title2` |
| Step title | Newsreader Medium | 22 / 27 | `.title3` |
| Reading body | Newsreader Regular | 17 / 27 compact and book, 18 / 29 open, 19.5 / 31 focus | `.body` |
| Capture field | Newsreader Regular | 19 / 27, and 26 / 36 on the tabletop top half | `.title3` |
| Slip | Newsreader Regular | 16 / 22 | `.callout` |
| Reason, prompt, empty state | Newsreader Italic | 15 / 20, 16 / 22, 17 / 25 | `.subheadline`, `.callout`, `.body` |
| Control and row label | Hanken Grotesk Medium or Semibold | 15 | `.subheadline` |
| Supporting text | Hanken Grotesk Regular | 13 / 18 | `.footnote` |
| Section label | Hanken Grotesk Semibold, uppercase, 0.08 em tracking, `muted` | 11 | `.caption2` |
| Open note ID | JetBrains Mono Semibold, accent | 14 | `.footnote` |
| List ID, badge, metadata | JetBrains Mono Medium or Semibold | 12 | `.caption` |

Italic Newsreader is reserved for voice: reasons, prompts, empty states and book titles. Never set a note's text in the sans face. Keep the reading measure near 680 pt in focus mode and let it fill the pane otherwise.

**Shape**

- Panels that touch a display corner take their radius from the hardware (section 6).
- Inside them, radii grow with size: 6 for slips, 8 for rows and small buttons, 10 for fields, cards and primary buttons, 14 for chips, the checklist card and the toast.
- Every control has a hit target of at least 44 by 44 pt.

**Icons**

The web app uses typographic glyphs and no icon set. On iOS the tab strip and toolbars expect symbols that scale and adapt, so use SF Symbols there and keep the glyphs inside content, where they are part of the voice (the sequence arrows, the pilcrow and section marks in Library, the link arrow before an ID).

| Where | Symbol |
| --- | --- |
| Capture, Inbox, Box, Review, Library | `square.and.pencil`, `tray`, `archivebox`, `checkmark.circle`, `books.vertical` |
| Search, Edit, More | `magnifyingglass`, `pencil`, `ellipsis` |
| Sequence, Connections, Graph | `list.bullet.indent`, `link`, `point.3.connected.trianglepath.dotted` |
| Dictate, Random, Export | `mic`, `shuffle`, `square.and.arrow.up` |

This swaps the prototype's glyph tabs for symbols and is listed in section 12 for sign-off. No emoji anywhere.

**Motion and feedback**

- Content enters by rising 6 pt while fading in, over 0.18 to 0.35 seconds, with the curve `cubic-bezier(0.2, 0.75, 0.2, 1)`. Nothing bounces.
- Inbox slips stagger by 35 ms, at most eight. Graph nodes glide for 0.4 seconds when the centre changes.
- Let the system animate posture changes. Add no custom animation to folding or unfolding.
- With Reduce Motion on, replace every movement with a short fade.
- Haptics: a success tap when a note is filed, a light tap when a slip is saved, a selection tick when a placement candidate is picked. Nothing else.

## 9. Localisation and accessibility

**Languages.** English and Arabic ship together from the first build. Arabic is a first language of this product, not a later translation pass, so build every screen in both from the start.

**Strings**

- Put every string in a String Catalog. The source for both languages is `logic/slipbox-i18n.js`, which has three parts: `D`, a dictionary of fixed strings; `R`, patterns for sentences with values in them; and `PL` and `AGOW`, the Arabic plural forms.
- Each pattern in `R` becomes one catalog entry with format arguments. "Filed as 2a3." has one argument and "Nothing connects 1a2 and 2a yet." has two, positioned so Arabic can reorder them.
- Counts use the catalog's plural variations. The prototype's `P()` uses four Arabic forms (one, two, 3 to 10, 11 and above) and writes "one" and "two" as words without a digit. Map these to the Arabic plural categories and keep the wording.
- Relative times ("3 h ago", "2 days ago") follow `ago()` in the core file and its Arabic forms in `AGOW`. Keep this compact wording instead of the system's relative formatter so both platforms read the same.
- About forty Arabic strings were added for this mobile design (the Library groups, the toolbar labels, the posture-specific hints). They were drafted during design and have not been reviewed by a native editor. They are grouped at the top of `D`. Mark them "needs review" in the catalog.
- The in-app language setting overrides the system language. If the system's per-app language setting covers this, use it in place of a custom switch and note the change under section 12.

**Right to left**

- Use leading and trailing for every inset, alignment and swipe. Pages A and B swap sides. The control strip stays on the right (section 6).
- Directional glyphs flip: the back chevron, the link arrow before an ID, and the sequence arrows that point sideways. Up and down arrows do not.
- Note text, slips, titles and reasons are the user's own writing and may be in either language whatever the interface language is. Set their direction from their content, per paragraph, as the prototype does with `dir="auto"`.
- Luhmann IDs always render left to right in Latin digits and the mono face, even inside Arabic sentences. Isolate them so the bidirectional algorithm cannot reorder `2a1`.
- Typed Arabic-Indic digits are accepted wherever an ID or a number is entered and are normalised by `digits()`.
- Search and duplicate checks use `fold()` so that diacritics, alef and hamza variants and ta marbuta do not block a match.
- Arabic reading text uses Noto Naskh Arabic with more line height than Latin: about 1.8 for the body. Check the note title at every posture, since Naskh sets taller.

**Accessibility**

- VoiceOver: every toolbar and tab item has a label from the dictionary ("Previous slip", "Show the sequence", "See in graph"). Read a Luhmann ID character by character.
- The note checklist reads as five items with their state. The two the user can tick are toggles. The three computed ones are static text with the reason they are not met.
- Processing steps announce "Step 1 of 3, complete", and the status line is a live region that speaks when it changes.
- The graph exposes each node as an element in ID order: "2a1, title, 3 links out, 2 in, island" with the actions Open and Centre here. Edge types are also conveyed in the Connections lists, so nobody has to explore the canvas by touch to learn them.
- Toasts post an announcement. Their Undo action stays reachable for the full five seconds and through the VoiceOver actions rotor.
- Dynamic Type: all text scales (section 8). At accessibility sizes, regular width falls back to one page at a time, exactly as compact does, in place of squeezing two.
- Contrast: the token pairs in `design/Accessibility.md` already meet 4.5:1 for text and 3:1 for marks. Keep to those pairings. With Increase Contrast on, make panel fills fully opaque and use `ink-3` in place of `muted`.
- Reduce Transparency: drop the blobs and use opaque `paper` and `paper-2` for the two pages.
- Reduce Motion: see section 8.
- Hardware keyboard: Command K for search, Command N for a new capture, Command Return to save or file, Escape to close a sheet.
- Voice Control and Switch Control work when every control is a real button with a label. Do not attach tap gestures to plain views.

## 10. Platform services

**App structure**

Three layers, so the rules can be tested without a simulator and the screens stay thin.

| Layer | Holds | Depends on |
| --- | --- | --- |
| `SlipboxCore` (Swift package) | The types in section 4 and the pure functions in section 5 | Foundation only |
| `BoxStore` | The one slip-box document in memory, every mutation as a named method (file a slip, add a link, split, delete, undo), and saving | `SlipboxCore` |
| Features | One folder per tab, plus Search, Settings and shared components | `BoxStore`, SwiftUI |

The prototype keeps one state object and derives every screen from it in `renderVals()`. Keep that shape: views read derived values from the store and call its methods. No view edits the document directly.

**Saving**

- A slip-box is small: hundreds of notes, well under a megabyte. Store it as one JSON file in Application Support using the backup envelope from section 4, written atomically.
- Save after every change, debounced by about 300 ms, and immediately when the app moves to the background.
- Keep preferences (coaching, appearance, language) in user defaults.
- Hide the store behind a protocol so a database or sync engine can replace the file later without touching the screens.
- The status line reads "Saved on this device", or "Saving…" while a write is pending. If a write fails, show the error banner "Couldn't save your last change on this device. Storage may be full." with the action "Download a backup".
- Exclude nothing from the device backup. This file is the user's thinking.

**First launch.** Start with an empty box and the three-step welcome. Use the sample data in `SEED` for previews, tests and a "Load sample box" action in debug builds only.

**State restoration.** Per scene, restore the selected tab, the open note, whether it was being edited, the Sequence or Connections choice, the graph mode and depth, the open project, and any unsent text: the capture field, a slip's processing draft, a literature note in progress. A posture change must never lose text or scroll position.

**Accounts and sync.** Not in this version. The prototype signs in a sample account automatically and its "Synced" and "Offline" states are simulated. Leave out the Account section of Settings, Sign out and Delete account. Do not build a placeholder sign-in.

**Settings and data**

A sheet opened from the bottom of the Library list, with four groups:

1. Language: English or العربية.
2. Appearance: System, Light or Dark.
3. Method coaching: Strong ("Checklist and a question on every note"), Light ("Checklist only"), Off ("Just the tools").
4. Your data: a line of counts ("16 notes · 7 in inbox · 8 sources · 8 literature notes"), "Download backup (.json)", "Export as Markdown", "Import backup…", and "Delete all notes" in the destructive style.

**Backup, export and import**

- Backup: the envelope from section 4, named `slipbox-2026-11-27.json`, offered through the system share sheet or file exporter.
- Markdown export of the box: `boxMarkdown()`, named `slipbox.md`. Notes in ID order, each with its body, source line and outgoing links with reasons.
- Project export: `projectMarkdown()`, named from the project title in lower case with hyphens, or `draft.md`. "Copy Markdown" puts the same text on the pasteboard and confirms with a toast.
- Import: the system file importer limited to JSON. Run `validateImport()`, show its message inline in Settings on failure, and on success ask before replacing: "This replaces everything with 16 notes, 7 slips and 8 sources from backup.json. Download a backup first if you're unsure."
- A backup made by the web app must import here unchanged, and the other way round. Section 11 tests this with the sample data.
- "Delete all notes" confirms with "Delete every note?" and the body text from the prototype, then leaves an empty box.

**Dictation**

- Use the Speech framework with the microphone, recognising in the app's language (English or Arabic) and on the device where the language supports it.
- Dictated text is appended to whatever is already in the field, and stays editable. The button reads "Speak" and changes to "Listening… tap to stop" in the accent colour with a pulsing dot (a steady dot under Reduce Motion).
- Ask for microphone and speech permission the first time the button is tapped, never at launch. Write the two purpose strings in both languages.
- If permission is denied or recognition is unavailable, keep the button visible, explain in one line under the field, and offer to open Settings. The system keyboard's own dictation keeps working either way.
- Stop listening when the slip is saved, the tab changes or the app leaves the foreground.

**Toasts.** One custom component: a dark capsule with a message and at most one action, shown for about five seconds, replaced by the next toast if one arrives. Undo for discard and delete lives here. Position rules are in section 6.

**Privacy.** Everything stays on the device. No analytics, no network calls and no third-party SDKs in this version. The privacy manifest declares only the user-defaults and file-timestamp reasons the app actually needs.

## 11. Build order with acceptance checks

Build in this order. The rules come first because everything depends on them, and the adaptive shell comes before any real screen because it is the part specific to this device and the most likely to surprise. Do not start a milestone until the one before it passes.

**Every milestone must also pass these**

- Runs in the Duo simulator in all four postures (section 6) and on one ordinary iPhone.
- Light and dark, English and Arabic.
- No control and no line of text on the fold or under a camera.
- Rotating, folding and unfolding mid-task loses no text, selection or scroll position.
- Unit tests pass. Screens match their renders in `screens/` for layout, hierarchy and copy.

**M1. Project and foundations**

Xcode project, the `SlipboxCore` package, bundled fonts, colour assets for both themes, the type styles from section 8, an empty String Catalog with both languages.

- The app launches to five empty tabs on `bg` with the three blobs.
- The tabs and search sit on the system's right-edge strip on the outer display and the open inner display, and in a horizontal bar in inner portrait, with no custom bar code.
- A specimen screen shows every colour token and type style in both themes.

**M2. Core rules**

Port the functions in section 5 and load `SEED` as a fixture with fixed timestamps. All of the following are unit tests on the sample data. The sample's times are offsets from now, so inject a fixed clock and keep the offsets. The relative-time row is for 1 minute, 5 minutes, 3 hours, 2 days and 60 days before that clock.

| Function | Expected |
| --- | --- |
| Sorted IDs | `1 1a 1a1 1a2 1b 2 2a 2a1 2a2 2b 2b1 3 3a 3b 3c 4` |
| `cmpId` | `1a` before `1a1`, `2` before `10`, `1z` before `1aa` |
| `isValidId` | True for `1`, `1a`, `1a1`, `1a1b2`. False for `a1`, `1A` and the empty string |
| `nextChild` | root gives `5`, `1` gives `1c`, `1a` gives `1a3`, `1a1` gives `1a1a`, `2a` gives `2a3`, `2a1` gives `2a1a`, `3` gives `3d`, `3b` gives `3b1`, `4` gives `4a` |
| `nextChild` after deleting `2a2` | `2a` still gives `2a3` |
| `fold` | `أَحْمَدُ ١٢٣ Édit` gives `احمد 123 édit` |
| `toId` | `٢A 1` gives `2a1` |
| `reachable` | True for `1a2`, `2a1`, `3c`. False for `4` |
| `connected` | True for `1a` and `1a2`, and for `2a` and `2a1`. False for `2a2` and `3c`, and for `1a2` and `2a` |
| `buildReview` | No reason: `2a1` to `1a2`, `2b1` to `3c`. Islands: `4`. Unreachable: `4`. Unchecked: `3b`, `4`. Worth another look: `4`, `2`, `2b`. Total 6 |
| `buildGraph` around `2a1`, 1 step | Nodes `1a 1a2 1b 2a 2a1 3c`, 7 edges |
| `buildGraph` around `2a1`, 2 steps | 15 nodes, 25 edges |
| `buildGraph` whole box | 16 nodes, 25 edges: 12 sequence, 13 link, 1 of them weak |
| `ago` | `1 min ago`, `5 min ago`, `3 h ago`, `2 days ago`, `2 months ago` |
| Search for `2a` | `2a`, `2a1`, `2a2` |
| Search for `divers` | `1`, `1a`, `1a1`, `1a2`, `1b`, `2a1` by title, then `2a2`, `3` by body |
| Project "When to diversify a design team" | 6 notes, about 256 words, one gap between `2a2` and `3c` |
| Project "Running inclusive critiques" | 4 notes, about 89 words, one gap between `3c` and `1b` |
| `validateImport` errors | "Note ID "a1" isn't a valid Luhmann ID.", "Two notes share the ID 1.", "That file doesn't look like a Slipbox export: no notes found." |

**M3. Store, saving and backup**

- Changes survive a force quit.
- A backup exported by the web app imports with 16 notes, 7 slips, 8 sources, 8 literature notes, 5 index entries and 2 projects.
- A backup exported here, imported and exported again is identical apart from `exportedAt`.
- A deleted note keeps its ID reserved after a save and reload.

**M4. Adaptive shell**

The two-page container, navigation and toolbars for all five tabs, with placeholder content.

- Each tab shows the pages listed in section 6 for compact and regular width.
- Partly folded, the two pages are equal and the divider sits on the fold.
- In inner portrait and tabletop, page B is above the fold and page A below it.
- In Arabic the pages swap sides and the strip stays on the right.
- Toolbar items for each screen appear on the strip in the order given, and overflow into the system menu when space runs out.

**M5. Box**

- Opening `2a1` shows its breadcrumb, source line and "4/5", with "Every link says why" unmet and "1 link without a reason" beneath it.
- Typing `[[3c]]` in the body and tapping Done adds a link to `3c` with an empty reason, once.
- Adding a reason to the link from `2b1` to `3c` removes it from Review and changes that edge in the graph from dotted to dashed.
- Split creates `2a1a`, linked back with "Split from 2a1."
- Deleting `2a` shows "2 notes follow it in the sequence and 1 note links to it.", opens `2`, and Undo restores it.
- A new note left empty disappears when the user navigates away.
- Focus mode is offered only when open flat.

**M6. Capture and Inbox**

- Saving a thought puts it first in the inbox and updates the tab badge.
- The File button stays disabled, and the status line reads each message from section 5 in turn, until all four conditions hold.
- Pasting the slip text into the body shows "Rephrase before filing."
- Choosing "after 2a" shows "becomes 2a3", and filing shows "Filed as 2a3." with "Next slip (6)".
- Discard removes the slip and Undo returns it to the same position.
- In tabletop, the capture text is above the fold and the buttons below it.

**M7. Review and Graph**

- Review shows "6 things to tend to" on the sample data and the Review tab badge reads 6.
- Typing a reason keeps the row in place until the user leaves Review.
- Linking the island `4` to any note removes it from Islands.
- The graph draws the node and edge counts from M2, with the three edge styles distinguishable without colour.
- Selecting a node fills the card. The card never crosses the fold.
- Graph opened from a note returns to the note. Opened from Library, it returns to Library.

**M8. Library**

- A literature note of 281 characters shows the over-length warning and still saves. One of 601 cannot be saved.
- "Develop" on L-21 opens processing with "From L-21: …" quoted and the source pre-filled.
- Adding a duplicate source, a year that is not three or four digits, or an empty title shows the matching error. A new literature note on the sample data gets the ID L-51.
- Removing a source states how many literature notes and citations are affected.
- The sample project shows one gap row. "Add bridge" replaces it with an editable bridge and the meta line drops the gap.
- Exported Markdown matches `projectMarkdown()` character for character.

**M9. Search, Settings and dictation**

- Search results match M2 and open the right destination for each group.
- Changing language flips the layout immediately and keeps the current screen.
- Coaching Off hides the checklist and the prompt. Light hides only the prompt.
- Dictation appends to existing text in English and in Arabic, and the denied-permission state explains itself.

**M10. Quality pass**

- VoiceOver can complete the full loop without sight: capture, process, file, add a link reason, find the note by search.
- At the largest Dynamic Type size no text is clipped and regular width shows one page at a time.
- Reduce Motion, Reduce Transparency and Increase Contrast each change what section 9 says they change.
- Every Arabic screen has been checked for mirrored layout, unmirrored IDs and correct plural forms for 1, 2, 5 and 11.
- State restoration brings back the tab, note and any unsent text after the app is terminated in the background.
- Side-by-side screenshots against the ten designed screens show no difference in hierarchy, spacing rhythm or copy.

## 12. Open decisions and things to verify

**Decisions for the product owner**

Each has a recommendation that this document already assumes. Change any of them before M1 and tell Claude Code which sections it touches.

| Decision | Recommendation | Touches |
| --- | --- | --- |
| Icons on the tab strip and toolbars | SF Symbols there, typographic glyphs kept inside content | Section 8 |
| Minimum iOS version | iOS 27, so the fold and strip APIs need no fallback code. Older iPhones that cannot run iOS 27 are left out | Sections 1, 6 |
| First launch | An empty box with the welcome steps, no sample notes | Section 10 |
| Language switch | Keep the in-app setting, as the web app has it | Sections 9, 10 |
| Graph layout | Keep the prototype's fixed ring layout for this version. It is predictable and already tuned for 16 to a few hundred notes | Sections 5, 7 |
| Accounts and sync | Leave out now. When it comes, iCloud avoids a sign-in screen and suits a single-user notebook | Section 10 |
| Arabic copy | A native editor reviews the forty or so strings added for mobile and every string that is new in this document ("Saved on this device", the permission texts) | Section 9 |
| App icon and name | Not designed yet. The Slipbox mark from the web app, a small index-card box, is the starting point | None |
| Ordinary iPhones | They get the compact layout with the standard bottom tab bar. This was designed for the Duo outer display and has not been reviewed on a tall, narrow screen | Sections 6, 7 |

**For Claude Code to verify in the SDK before relying on it**

The design was made from Apple's published guidance and developer talks, without the device or Xcode 27.1 at hand. Treat these as claims to confirm on the first day.

- Point sizes. Apple has published pixel sizes for both displays but no point sizes. The prototype's 466 x 678 and 951 x 669 are an inference. Nothing in the app may depend on them.
- API names that Apple's talk shows with code: `horizontalSizeClass`, `TabView` with `Tab`, `NavigationSplitView`, `ConcentricRectangle`, `ReservedRegion` and `UIViewReservedRegion`. Confirm signatures.
- API names that the design guidance mentions without code: `ArrangementView` and `UIArrangementViewController`, `ToolbarItemVisibilityPriority`, `ToolbarVerticalCompressionBehavior`, `ToolbarOverflowMenu`. Confirm that each exists under that name and does what section 6 expects before using it.
- Whether `NavigationSplitView` alone stacks page B over page A in inner portrait and tabletop, or whether the arrangement container is needed for that.
- How search is best placed on the strip: a search-role tab or toolbar search.
- Whether a toolbar item on the strip can carry a count badge. If it cannot, show the Connections count in the item's label for VoiceOver and as a small mark on the symbol.
- Whether on-device speech recognition is available for Arabic on this device.
- How the Duo simulator switches posture, so the checks in section 11 can be run for all four.

If something in sections 6 to 8 cannot be built as written with the system containers, stop and report it with what the SDK does offer. Do not work around it by drawing a custom strip or reading the screen size.

**Known limits of the prototype**

- It is a web page inside a drawn device frame. Its strip, sheets and fold handling imitate the system and are not pixel references for system chrome.
- It was checked in a local browser render in four postures, light and dark, English and Arabic, and not on a device.
- Its sign-in, sync status and offline banner are simulated.
- It parses inline links only when editing ends and has no drag to reorder, no pinch to zoom and no haptics. Sections 7 and 8 add these for the native app.

**Sources**

- [Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo), Apple Human Interface Guidelines
- [Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461/), Apple developer tech talk
- [Design for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111466/), Apple developer tech talk
- "Strike a pose with adaptive layouts on iPhone Duo", the related Apple tech talk, not yet reviewed for this document and worth watching before M4
- [Slipbox for iPhone Duo](https://claude.ai/artifact/5uFGXYGAd9cjVMajLSFVeT), the design canvas with the ten screens and the prototype
