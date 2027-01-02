# Slipbox for iPhone Duo (native iOS)

Built from `../reference/HANDOVER.md`. Milestones refer to its section 11.

## What's here

`SlipboxCore/` is a Swift package with the slip-box's types and rules (sections 4 and 5), Foundation only, no UI. It drops into the Xcode project unchanged.

| File | Holds |
| --- | --- |
| `Models.swift` | Note, Fleeting, Source, LitNote, IndexEntry, Project, Box, and the preferences, with the web app's JSON keys |
| `LuhmannID.swift` | segs, cmpId, parentOf, lineage, isValidId, nextChild |
| `Text.swift` | digits, fold, toId, inline `[[id]]` links, plain, trunc (JavaScript lengths: UTF-16) |
| `Time.swift` | ago, slip age and staleness, the thinking prompts |
| `Graph.swift` | reachable, connected, buildGraph, buildReview |
| `Rules.swift` | the five checks, processing a slip (status line, candidates, copy check), literature, source and index validation |
| `SearchAndProjects.swift` | search ranking and snippets, project outlines (gaps, words), boxMarkdown, projectMarkdown |
| `Backup.swift` | the backup envelope, validateImport, migrate |
| `Mutations.swift` | every change as a named method: capture, file, discard/restore, finish editing, split, delete/undelete, develop, sources, index, projects |
| `Seed.swift` | the sample box, generated from `SEED`, with times relative to an injected clock |

User-facing messages come back as values (`ProcessStatus`, `LitWarning`, `ImportError`, `Ago`…) with an `english` property in the prototype's wording, so the app can map them to the String Catalog.

## Tests

```bash
cd ios/SlipboxCore && swift test        # on a Mac with Xcode, or any Swift 6 toolchain
```

66 tests in 10 suites, all passing on Swift 6.4.3 (56 for the rules below, 10 for sync):

- **M2:** every row of the M2 table.
- **M3, logic half:** a backup made by the web app imports as the same box; an export → import → export round trip is identical apart from `exportedAt`; deleted IDs stay reserved after reload.
- **Rule halves of M5, M6, M8:** checks on 2a1; `[[3c]]` added once; split to 2a1a; deleting 2a and undoing; the status line in order; filing as 2a3; discard and undo; 281/601 characters; L-51; Develop; source and index errors; the gap and bridge; Markdown identical to the web app.

`Tests/make-fixtures.cjs` rebuilds the fixtures (a web-app backup and the web app's Markdown) from `reference/logic/slipbox-core.js`, at the same fixed clock the tests use.

## Sync (Firebase)

`Sync.swift` in SlipboxCore holds the sync rules, shared exactly with the desktop app: the Firestore layout, merging, and keeping both notes when two devices file the same ID. 10 tests cover them, including reading every document the desktop writes. Wiring Firebase into the app is next; the plan and the code are in [`SYNC.md`](SYNC.md).

## The app: `Slipbox/`

```bash
cd ios/Slipbox && xcodegen        # generates Slipbox.xcodeproj from project.yml
```

`project.yml` is the source of truth for the project: iOS 27.1 (the first release with the fold APIs), iPhone only, `SlipboxCore` as a local package, and a test action that runs the app's tests and the core's.

| Path | Holds |
| --- | --- |
| `App/` | `SlipboxApp`; `RootView` (the five tabs in a system `TabView` with the Inbox and Review badges, the search and settings sheets, the toast, saving on background, ⌘K and ⌘N); `AppState` (navigation and unsent drafts, restored per scene) |
| `Store/` | `BoxStore`: the box in memory, `update(_:)` behind every named mutation, saving debounced by 300 ms and flushed on background, and toasts. `BoxPersistence`: one JSON file in Application Support, in the backup envelope's format, written atomically |
| `Shared/` | `Posture` (compact, open, portrait, book or tabletop, from the size class and the fold's reserved region), `TwoPage` (pages A and B in a split `ArrangementView`), components, the localized wording of core messages, the toast, and the export documents |
| `Features/` | One folder per tab (Capture, Inbox, Box, Review, Library, Projects), plus Graph, Search, Settings and the debug-only Specimen. Each folder adds its own store mutations in a `BoxStore` extension |
| `Theme/` | Colour tokens (`.token(.ink)`), the type scale (`.typeStyle(.noteTitle)`), and the backdrop |
| `Resources/` | Colours generated from `tokens.json` by `Tools/make-colors.swift`, the five OFL font families with their licences, `Localizable.xcstrings` and `InfoPlist.xcstrings` (en, ar) |
| `SlipboxTests/` | M3, store half: changes survive a reload (a force quit), a deleted ID stays reserved after a reload, and first launch is empty |

Debug launch arguments for checking screens: `-SlipboxSample`, `-SlipboxTab inbox`, `-SlipboxNote 2a1`, `-SlipboxLibrary lit|sources|index|graph|projects`.

### What was checked

Builds clean. All 60 tests pass: 56 core and 4 store. Every screen was checked in light, dark and Arabic on the iPhone 18 Pro simulator (compact width) with the sample box.

| Milestone | Checked on the simulator |
| --- | --- |
| M1 | Five tabs on `bg`; the specimen; all eight fonts load |
| M3 | A reload keeps changes; deleted IDs stay reserved (unit tests) |
| M5 | 2a1 shows the breadcrumb, the source line, 4/5 and "1 link without a reason"; `[[3c]]` + Done adds the link once; split gives 2a1a with "Split from 2a1."; deleting 2a states its counts and opens 2; an empty new note disappears. Undo is checked from the code only (the toast closed first) |
| M6 | Saving updates the badge; the status line steps through its messages; pasting the slip text shows "Rephrase before filing."; "after 2a · becomes 2a3"; "Filed as 2a3." with "Next slip (6)"; Discard and Undo restore the slip's position |
| M7 | "6 things to tend to" and badge 6; a reason row stays until leaving Review; linking island 4 clears Islands; the graph draws the core's nodes and edges in three styles; selecting fills the card; Back from a note returns to it |
| M8 | Rule results (281 and 601 characters, L-51, Develop on L-21, source errors, removal counts, the gap and bridge) run against the core; lists, the index error and the bridge replacing the gap checked on screen |
| M9 | Search for "2a" and "divers" matches M2, and the results open the right places; coaching writes the preference; Settings in three appearances |

The Arabic in the catalog comes from `reference/logic/slipbox-i18n.js`. It was generated by running the prototype's own translation function on every key, so its dictionary, sentence patterns and four plural forms carry over. The 60 strings that are new in this app, plus the source and project kinds and the permission texts, are hand-translated and marked "needs review" (section 12).

### Decisions and differences

- **Search is a toolbar button, not a tab.** On iPhone the tab bar holds five items. A sixth search tab pushes Review and Library behind "More", and the system then attaches search to every tab. A toolbar button matches section 3.
- **The two pages are an `ArrangementView`, not a `NavigationSplitView`.** Its split style puts the pages side by side when the space is wider than tall and stacks them when taller, and it adapts to the fold. That answers section 12's question about inner portrait and tabletop. Navigation stays outside it, as Apple's guidance asks.
- **Language uses the system's per-app setting.** The Language row in Settings opens it. Section 9 allows this. The switch takes effect when the app next opens; state restoration brings back the screen.
- **Icons follow section 8's table** (since Jan 2, see [Lamplight, finished](#lamplight-finished-jan-2)). The first build used the closest SF Symbol to each of the prototype's typed glyphs, which read as a blank box, a bare tick and a menu.
- **The tab badges use the system colour.** SwiftUI's tab badge has no colour option, so Inbox is not yellow and Review is not rust.
- **Some text follows the prototype over the handover,** as section 2 asks: "Haven't seen these in a while" for the resurface queue, "Write a bridge" on gap rows, and "Settings & data".

## Not done yet

- **The Duo postures are not checked.** Xcode 27.2 has the iPhone Duo device type, but the installed iOS 27.2 runtime (24B8117) does not support it: `simctl create` fails with "Incompatible device". Everything specific to regular width was checked only by reading the code: the right-edge strip, the two pages, book and tabletop, focus mode, the fold-aware toast and graph card, and the toolbar overflow. Those checks wait for a runtime that supports the Duo.
- **Dictation** builds on `SpeechAnalyzer`, but granting or denying permission and live speech were not tested on the simulator. Whether on-device Arabic recognition exists on the Duo is still open (section 12).
- **M10, the quality pass, has not been done as a separate pass.** That covers the full VoiceOver loop, the largest Dynamic Type size, Reduce Motion, Reduce Transparency and Increase Contrast, plural forms for 1, 2, 5 and 11 on every screen, and side-by-side comparison with the ten designed screens. The support is in the code: accessibility labels, the "Step 1 of 3" announcements, graph nodes as accessibility elements, opaque pages under Reduce Transparency and Increase Contrast, the one-page fallback at accessibility sizes, and fades under Reduce Motion.
- **English singulars in strings with two or more counts** still read in the plural, for example "1 links out · 0 in" in the graph card. Strings with one count, the delete message and the project meta line have proper plural forms.

## Capture from anywhere (build list item 1)

Every way in saves a slip to the inbox with its origin, shown with an icon on each inbox row (VoiceOver reads "From Siri").

| Way in | What happens | Origin |
| --- | --- | --- |
| Siri: "Add a slip to Slipbox" | Siri asks for the thought and saves it without opening the app; the confirmation shows the slip with Undo | Siri |
| Shortcuts | "Add a slip" (saves) and "Quick slip" (opens the sheet, optionally listening) | Siri / Shortcuts |
| Action button | Settings › Action Button › Controls › Slipbox › "Dictate a slip", or Shortcut › "Quick slip" | Action button |
| Control Center | Add the "New slip" or "Dictate a slip" control | Control Center / Action button |
| Lock Screen | Widgets: New slip, Dictate a slip, Inbox (count and going stale) | Lock Screen |

The quick slip is a sheet over whatever is open (`Features/Capture/QuickSlipSheet.swift`), with a badge for where it was opened from, Cancel and Save in the bar, and Speak/Stop and Save to inbox under the field.

**Pieces.** `SlipboxCore/Capture.swift`: origins, the capture queue and the widgets' snapshot (tested in `CaptureTests`). `Slipbox/AppShared/`: compiled into the app and the extensions: the App Group folder, `slipbox://` links and `QuickSlipIntent`. `Features/Capture/CaptureIntents.swift`: Siri's "Add a slip", Undo, the App Shortcuts. `SlipboxWidgets/`: the widget extension (Lock Screen widgets and the controls).

**App Group.** `group.app.slipbox.Slipbox` lets the widgets read the inbox counts and lets extensions hand slips to the app through a queue folder (one file per slip, moved into the inbox whenever the app becomes active). Set your team on both targets in Xcode (Signing & Capabilities); the App Group entitlement is already in `project.yml`. If your account refuses the App Group, remove the `entitlements` blocks from `project.yml`, run `xcodegen` and build again: the app still works, Siri still saves (it runs in the app), the capture widgets and controls still open the quick slip, and the Inbox widget shows "Open Slipbox to see your inbox".

## Share sheet (item 2)

"Slipbox" in the share sheet (`Slipbox/SlipboxShare/`) shows the quote (the selection in Safari, or the shared text), a card for the page it came from, and a "Your thought" field. Save writes one slip to the App Group queue: the thought, the quote in quotation marks, then "— title · address" (`SharedClip` in `SlipboxCore/Capture.swift`, tested in `ShareSheetTests`). Its origin is "Shared from <site>". The app moves it into the inbox the next time it becomes active. In Safari, `Preprocess.js` hands over the page's title, address and selected text. Without the App Group the sheet says it can't save, and Save stays off.

## Drag across the fold to link (item 3)

With both pages showing (open flat, book), drag a note from the sequence on page A onto the note on
page B. Page B outlines itself ("Drop to link with 2a1") and the drop opens **Why are they linked?**
at the bottom of the page: the reason is required, the Link button stays off until there is one.
Linking a pair that is already linked edits that link's reason instead of adding a second one.

Every way to start it ends in the same card:

| Way in | Where |
| --- | --- |
| Drag a row across the fold | Sequence list on page A (`LinkableRow` in `BoxSidePage.swift`) |
| Long-press a row › **Link with 2a1…** | The same rows' context menu |
| VoiceOver: actions rotor › **Link with 2a1** | The same rows |
| More (⋯) › **Link to…** | Picks any note from a searchable list (`LinkPickerSheet`), works in one-page layouts too |

The dragged item is a `NoteRef` with its own type, `app.slipbox.note` (declared in `project.yml`),
so nothing outside Slipbox accepts it. Link types come in item 4. The pages now pad themselves above
the keyboard's Done bar (`keyboardBarHeight`), which used to cover controls at the bottom of page B.

Checked in the iPhone Duo simulator: menu and More › Link to… paths, reason required, link saved.
The simulator lit the drop target but never completed a synthetic drag, so **try the finger drag on
the Duo** (open flat and book).

## Link types (item 4)

A link can say what kind it is: **Supports**, **Contradicts**, **Extends** or **Example of**. The type is
optional and the reason stays required. Pick it in "Why are they linked?" (tap a chosen chip again to
clear it), or later from the small menu under each link on page A's Connections ("Add type").

- **Data.** `Link.type` is optional; the JSON key `type` holds `supports`, `contradicts`, `extends` or
  `example`. Untyped links (every link made before this) are written exactly as before, with no `type`
  key. A value an older app doesn't know reads as untyped, so a newer phone can't break an older Mac.
  Both apps keep the field through import and sync (`migrate` in `Backup.swift` and in
  `desktop/src/core.js`, which used to rebuild links as `{to, reason}` and would have dropped it).
- **Graph.** Typed links take their type's colour and stroke (Supports green solid, Contradicts red dashed,
  Extends gold dotted, Example blue solid); the legend lists the types in view. Untyped links with a
  reason are now a neutral dash, so red means a contradiction or a missing reason.
- **Review.** "Open contradictions": Contradicts links that no note has resolved yet. A contradiction
  counts as resolved once a third note links to both sides. The Mac's Review lists them too, and both
  apps count them in the "things to tend to" total. The face-off view comes with item 7.
- The Mac shows types in Review and keeps them in its data; type chips on the Mac are D2.

## `[[` suggestions (item 5)

Typing `[[` in a note's body opens suggestions for the text after it, up to the caret:

- **Two pages (Duo open):** page A turns into the list ("[[ diver · 6 notes"), with the typed text marked in each title and a line on how linked the note is and its source. It goes back to Sequence or Connections when the link is done.
- **One page (closed, compact width, Focus):** the same list, shorter, sits just above the keyboard.
- Rows rank like search: exact ID, ID prefix, title, body. With nothing typed yet, recently opened notes. The note being edited is never offered.
- **New note “…”** files a note after this one (the next free child ID), titles it with what was typed, and links it.
- Picking writes `[[id]]` in place of `[[query` (and swallows a `]]` already there), puts the caret after it, and keeps the keyboard up. The link itself is made when editing ends, as before.
- Hardware keyboard: ↑ ↓ move, Return picks, Escape closes. VoiceOver announces the list when it opens; each row reads its ID and title.
- The list closes on a line break, `]`, a second `[`, or more than 40 characters.

In SlipboxCore: `openInlineLink(in:caret:)`, `completeInlineLink(in:_:id:)` and `inlineLinkSuggestions(_:in:excluding:)` (Text.swift), with offsets in UTF-16 like the Mac app, so D1 can share the rules. Tests: `InlineLinkTests`.

Checked in the Duo simulator: open (page A list, pick 1a) and closed (list above the keyboard, New note “quiet” → `[[2a1a]]`).

## Formatting (item 6)

The body is still plain Markdown text (sync, export and the Mac see the same characters). What changed is how it's written and read:

- **As you type:** `**bold**`, `_italic_` or `*italic*`, `~~strike~~`, `==highlight==`, `` `code` ``, `[[id]]`; lines starting `# `, `> `, `- ` and `- [ ] `. Styles nest and combine on one line (`**bold _italic_ inside**`, `***both***`).
- **Markers only on the current line:** elsewhere `**`, `_`, `[[` and the rest are hidden and only the styling shows; on the line with the caret they show small and faint. List and checklist markers stay visible, muted.
- **Select, then style:** selected text gets Bold, Italic, Highlight, Strikethrough and Code at the top of the edit menu. ⌘B and ⌘I work from a keyboard. Styling a styled selection removes the markers.
- **Symbol rail on the Duo:** with two pages, a column on the note's page while the body has the keyboard: Bold, Italic, Highlight, Heading, List, Quote, Link to note, Code (it scrolls when the keyboard leaves little room). With one page the same controls sit in the bar above the keyboard, before Done. Buttons show which styles are on at the caret (and say so to VoiceOver), and never put the keyboard away.
- **Reading:** markers are gone; lists get bullets, checklists boxes, quotes a rule, headings weight; `[[id]]` stays a chip that opens the note.
- No `/` menu: a note is one idea, not a page of blocks.

The editor is a `UITextView` (`Shared/MarkdownEditor.swift`), since SwiftUI's text field can't style text as it's typed. It never changes characters on its own: smart quotes, dashes and smart insert are off, and the store's copy is only pushed back into the view when it changed elsewhere (sync, a picked `[[link]]`). Rules in SlipboxCore (`Formatting.swift`: `formatLine`, `applyFormat`, `inlineStyle(at:in:)`), UTF-16 offsets like the Mac. Tests: `FormattingTests`.

Not yet: previews (search snippets, the Mac) still show the raw markers; `plain()` should drop them in both apps together, with D1. In the editor VoiceOver reads the raw markers; the reading view reads clean text.

A fold rebuilds the pages: the editor gives up the keyboard as it leaves the window, and the keyboard bar now also follows the keyboard's frame, so no empty Done bar is left behind.

Checked in the Duo simulator: open (rail, nested bold and italic, highlight, code, list, quote, markers hidden off the current line, `[[` pick with Return, reading view) and closed (formatting bar, Bold with no selection inserts a pair and shows as on), the selection menu (Select › Highlight), and folding closed and open with the keyboard up.

## Spreads and the switcher (item 7)

On two pages a segmented switcher sits on top of the left page and changes what that page shows; the note or the job on the right stays put.

- **Box: Sequence, Connections or Map.** Map is the note's neighbourhood as a small graph (1 or 2 steps), drawn with the graph's own canvas and coloured by link type, with a legend of the kinds present. Tapping a dot reads that note on the right. Each dot is a button with its ID, title and link counts. With three segments, Connections drops its count from the label (VoiceOver still hears it); segments are sized to their words (`apportionsSegmentWidthsByContent`, set once in `SlipboxApp`).
- **Inbox: Sort or Process.** Process is the existing one-slip-at-a-time page. Sort lists the slips on the left and the slip-box outline on the right (ID order, indented by depth, with a search). Hold a slip, drag it across the fold and drop it on a note: a popover on that note offers **File under 2a** or **Link to 2a**. Either way the slip opens in Process with that step done (the place chosen, or the link added with its reason still to write), so a slip never becomes a note without its own words. The twin without dragging: **File under…** and **Link to…** on every slip's context menu and as VoiceOver actions, in any posture, which pick the note from a searchable list. Slips travel as `app.slipbox.slip`, declared next to `app.slipbox.note` in `project.yml`.
- **Face-off** is not a mode. It opens from the **Face-off** button on any Contradicts link in Connections, and from Review's open contradictions. The two notes face each other across the fold on equal pages (`TwoPage(balanced:)`), stacked on one page, with "Why you linked them". **Close** returns you; **Still open** leaves them; **Resolve** asks what resolves it and files that sentence as a new note after the first one (2a1 → 2a1a), linked to both with "Resolves the contradiction between 2a1 and 1a2.", then opens it to explain. That note is what Review already counts as resolving a contradiction, so the pair leaves the queue.

Fixed on the way (item 6's editor): after a fold the body editor kept its open-flat width and ran past its box. A non-scrolling `UITextView` reports its text's width as its natural width; its horizontal compression resistance is now low so SwiftUI's width wins.

Checked in the Duo simulator: Map open flat; Sort by dragging a slip from the left page onto 2a and choosing File under 2a (Process opened with "File as 2a3"), and by the slip's menu › Link to… › 1b; face-off open flat from a Contradicts link, Resolve filed 2a1a linked to both and opened it in edit; face-off closed from Connections, Still open. App tests cover `AppState.sort`.

## Tabletop writing (item 8)

Half fold the Duo on a table with a project open in Library › Projects: the draft is on the top half and the bottom half is yours to work with.

- **Keyboard up (writing a bridge):** the draft keeps the top, and a strip just above the keyboard shows the **outline shelf**: where you are ("3 of 7") and the notes that could come next, the first marked **Next**. Tap one and it goes in after the bridge you are writing, with a new empty bridge after it, which takes the cursor. The shelf's suggestions (`nextNotesForDraft` in SlipboxCore) follow the slip-box from the note before the cursor: its children, then the rest of its line, the notes it links to, notes linking to it, then what comes after it in the box; notes already in the draft are left out. **Hide keyboard** brings the board back.
- **Keyboard down: the Outline board.** Every item of the draft as a numbered card, in a grid. Hold a card and drag it onto another to move it there; the same as **Move earlier**, **Move later** and **Remove from draft** on each card's menu and as VoiceOver actions. Tapping a note card opens it; tapping a bridge card (or a dashed "Bridge 2a2 → 3c" gap) puts the cursor in it on the draft above, scrolling it into view. **Keyboard** picks up where you were writing.
- Layout: `TwoPage(stripWhileTyping:)` holds the draft above the fold and the board below it, measured from the fold the system reports. When the keyboard comes up the window shrinks to the top half; normally that would set the pages side by side, so here the draft keeps that space and the shelf sits under it as a strip. The fold's frame is now in global coordinates (`foldFrame`), the space its readers measure themselves in. Draft items travel as `app.slipbox.draft-item`, declared in `project.yml`.

Checked in the Duo simulator, half open at 100° and turned so the fold runs across: the board below the draft; tapping bridge 3 on the board scrolled the draft to it and put the cursor in it; the shelf above the on-screen keyboard; tapping 1b on the shelf inserted it after the bridge with a new bridge focused ("5 of 9"); Hide keyboard showed the board with the new order; dragging 1b onto card 1 moved it to the front. Core tests cover the shelf's order.

## Revisit widget (item 9)

- **Home Screen, Revisit** (small and medium): one note you haven't touched in a while, a different one each day (it changes at midnight). The medium one says how long ("untouched 41 days") and has **Link it**, which opens the note on "Link 1 to…", and **Another**, which shows the next note without opening the app (an interactive widget button; `AnotherRevisitIntent`). Tapping the note opens it. The small one is the gold card from the design.
- **Lock Screen, Oldest untouched note** (circular: the days; rectangular: the days and the title). Tapping opens the note.
- The notes come from the snapshot the app already writes to the App Group (`WidgetSnapshot.revisit`, item 1): now up to a week of the longest untouched notes, where opening *or* editing a note counts as touching it, so a note you just wrote doesn't come up. `revisitCard(day:skip:)` picks the day's note (tested in `CaptureTests`). Opening a note from the widget counts as a visit, so it leaves the list.
- **Free account fallback.** Without the App Group there is no snapshot: the widget says **Pick a note to revisit · Opens Slipbox**, and tapping it opens Review scrolled to "Haven't seen these in a while" (`slipbox://revisit`). The Lock Screen widget shows the revisit symbol and opens the same place.
- New links: `slipbox://note/1?link=1` (open on Link to…).
- On the Mac this becomes a menu bar extra (D6).

Checked in the iPhone 18 Pro simulator: added the medium Revisit widget from the gallery (the small one previews as the gold card); Another moved from 2b to 1 without opening the app; Link it opened note 1 on "Link 1 to…"; with the snapshot file moved away (as when the App Group is refused) Another reloaded it to "Pick a note to revisit", and tapping that opened Review on "Haven't seen these in a while". Not checked in the simulator: the Lock Screen widget.

## Photo of a page (item 10)

In Library › Literature notes, the page button beside the source (**Photo of a page**) opens the camera, or **Choose a photo** from the library. The text is read on the iPhone (Vision's text recognition, any language it knows, nothing leaves the device). The photo shows each line it found; **drag over the lines you want**, or tap them one by one (the twin of the drag; dragging from a picked line unpicks). VoiceOver reads each line as a button that adds or leaves it out.

The note on the other page (below the photo on one screen) shows the source (the one you were writing about, changeable), the page number found in the running head or foot ("162 · THE DIFFERENCE", a lone "163"; chapter headings are skipped), and the quote: lines joined, words broken across lines put back together, "…" where it starts or stops mid-sentence and between lines left out. **Save quote** saves it as a literature note with the page, like the composer does (the same 600-character limit; the composer's "in your own words" nudge applies when you develop it). Core: `guessPageNumber`, `quoteFromLines`, `quoteFromRuns` (`PageTextTests`). The camera's permission text is in `project.yml` and `InfoPlist.xcstrings`. Not on the Mac.

Checked in the Duo simulator (no camera there, so from a photo of a rendered page): open flat, the page on one side and the note on the other; page 162 found; a drag picked two lines, a tap a third further down (" … " between); Save quote added it to The Difference with "p. 162".

## Graph filters (item 11)

The graph's filters decide what shows at full strength; the rest is dimmed to a quarter, never removed, so the shape of the box stays readable. **Show** notes with a source, without one, or both. **Links**: each link type (with its colour and stroke on the chip), links with no type, and the sequence. **Around**: everything, the current note at 1 or 2 steps (counted over the whole box, whatever the link filters), the islands, or one project's notes. "6 of 16 notes" shows on the graph and the panel while a filter is on; **Clear filters** puts everything back. Filters last while the app is open and are not saved.

Where it sits: in Library on two pages, the filters take page A, beside the graph on page B (the board's side panel); from the Box tab on two pages they are on page A above the selected note; on one page, the Filters button beside the graph's mode opens them in a sheet. Every chip is a button with its Selected state; a dimmed node says "dimmed by the filters" to VoiceOver. Core: `GraphFilter`, `applyGraphFilter` (`GraphFilterTests`). `FlowLayout` moved to Shared for the chips.

Checked: Duo open flat in Library (whole box, 2a1 · 1 step and Sequence off: 6 of 16 notes, the rest dimmed, only 2a1's links strong); iPhone 18 Pro, the Filters sheet, 2a1 · 2 steps.

## Suggested links (item 12)

Page A of the Box tab has a fourth view, **Might connect · 3**: notes that share ideas with the open one, found on the device by matching words (`suggestLinks` in SlipboxCore). Words are lower-cased and lightly stemmed ("framings" meets "framing"; Arabic drops its article), common words in English and Arabic are left out, rarer words count more (weighted by how few notes use them), and a shared two-word phrase ("shared frame") counts more again. It skips notes already linked either way, the note's parent and children, and pairs you have marked Not related. At most three, each with three match-strength marks and "Both mention *shared frame*, *judge*, *team*".

It never links by itself. **Link…** opens "Why are they linked?" on page B, as dragging across the fold does, and the link is made only once you write why; the row can also be dragged across the fold or linked from its menu. **Not related** hides that pair (with Undo); those answers stay on this device (UserDefaults), not in the synced box, so the Mac would offer the pair again once it gets suggestions. Below: **Linked · 5**, the notes it already connects with. With four views, page A shows the switcher as a pop-up menu when the segments don't fit at full length.

Checked on the Duo open flat on 2a1: 1, 2a2 and 1a1 offered; Link… on 2a2 opened the reason card with Link disabled until a reason was written, then linked it (2a2 moved to Linked); Not related on 1 hid it, with Undo. Not done from the board: highlighting the shared words in the note's text on page B.

## Highlights import (item 13)

Library › Literature notes › **Bring in highlights…** opens the import:

- **Kindle**: the Kindle app's Export notebook (the HTML file it emails) or My Clippings.txt from a Kindle. Repeated highlights (Kindle keeps every edit) count once; a note on a highlight comes along as "Your note: …".
- **Readwise**: paste the access token once. It is kept in the Keychain on this iPhone (`ReadwiseToken`, this device only), never in note data or sync; **Forget token** removes it. Sync reads every page of Readwise's export API.
- **PDF**: its highlight annotations, read by PDFKit with each page's label, and any note on them.
- **Paper book**: opens Photo of a page (item 10).

Then one page lists the books ("12 new" or "Up to date") and the other one book's highlights, each a toggle, all new ones kept to start with; **New · All** shows what is already in the box too, greyed. **Send 11 to inbox** puts each kept highlight in the inbox as a slip ("“quote” (p. 112)", origin "Kindle · Range"), adds the source if the box doesn't have it, and keeps **one literature note per book** listing the highlights with their pages (a later import adds to the same note). Nothing becomes a permanent note until it is written. A highlight already in the box (as a slip, in a literature note or in a note's text) is skipped and never sent twice. Core: `parseMyClippings`, `parseKindleNotebook`, `parseReadwiseExport`, `Box.importHighlights`, `Box.hasHighlight` (`HighlightsTests`). The box's data model is unchanged, so sync carries it as it is.

Checked on the Duo open flat, with files loaded through the debug-only `-SlipboxHighlights <path>` launch argument (the Files picker can't be driven in the simulator; it does open from the Kindle and PDF rows): a My Clippings file gave 2 books, Range 3 new and The Difference 1 new (its other highlight is already a literature note); with one left out, Send 3 to inbox made 3 slips, the Range source and its literature note with "(p. 112)" and "(p. 77)". A PDF with highlight annotations gave its title, author, page labels and note. Not checked: Readwise with a real token (Bashar's step).

## Audit fixes

- **Side rail**: Edit/Done, Focus/Exit focus and a project's Export are now an SF Symbol with a title (pencil/checkmark, the arrows, square.and.arrow.up). The Duo's rail shows the symbol, and the title is what VoiceOver and the large content viewer read.
- **Overflow**: a note's Link to…, Split note and Delete, and a project's Copy Markdown, Add a bridge and Delete project are `secondaryAction` toolbar items, so they live in the system's own overflow menu instead of a custom "…" menu.
- **Field borders**: text fields are drawn with `fieldBorder` (the `faint` token), 3.5:1 on white and 3.4:1 on the dark surface, where `rule` was 1.45:1 and 1.22:1 (WCAG 1.4.11). Cards and dividers keep `rule`.
- **Plurals**: "1 links out" and every other string where a number counts a noun now has String Catalog plural forms (substitutions when a string has several numbers), in English and Arabic (zero, one, two, few, many, other). "Label · N" strings need none.

## Lamplight dark theme (Dec 19)

From the canvas section "Dark theme · two directions", A boards. A style pass only: layout and flow are unchanged.

- **Colours** (`Tools/make-colors.swift`, run `swift ios/Slipbox/Tools/make-colors.swift` from the repository root): window #141210, panels #1C1A17, raised cards #24201C with a #3A352E hairline, text #EEE8DC / #B9B1A3, placeholders #9A9284, one accent #E8795C with #1A1310 on it. No glow blobs, yellow, olive, gold or blue in dark. New tokens: `edge` (field and control edges, 3:1), `on-accent`, `off-fill` / `off-label`, `graph-seq`, `sel-fill` / `sel-label`. Light keeps today's paper and #B23A22.
- **Type**: Newsreader for headings, quotes and notes; Hanken Grotesk for everything else. IDs and metadata are Hanken Grotesk semibold with tabular figures (`TypeFamily.ids`). Only `code` typed in a note's Markdown stays monospaced.
- **Components**: `SourceQuote` (quote card with a coral opening mark, the source under a hairline with a book symbol); primary buttons in the accent, disabled as a dashed outline with a readable label; Discard outlined in the accent; step numbers as 28 pt rings; placeholders in `faint`; graph lines by kind with the selected note's lines in the accent; selected chips on `sel-fill`.
- **Not matched**: the tab rail's pill, active item and badges are the system's (the badges stay system red, since this tab bar ignores a badge colour); link types keep their own colours (Supports green, Contradicts accent); the system segmented controls keep their look.

## Lamplight, finished (Jan 2)

Bashar kept Lamplight after the look review and asked for its weak spots to be fixed, the whole side rail included. Colours, symbols and weights only: every action is where it was.

**The rail.** The buttons above the tabs came out coral because `SlipboxRootView` sets `.tint(accent)` on the whole app, and toolbar items take the tint around them. Each item is now ink (`barInk()` in `Theme/Backdrop.swift`), and each tab's stack is too, for the system's Back and overflow buttons; `screenBackdrop()` and `.page(_:)` hand the accent back to the screen's own controls. On the rail coral now means the tab you are on, or Done.

| Button | Was | Is |
| --- | --- | --- |
| Capture, Inbox, Box, Review, Library | `pencil`, `rectangle`, `rectangle.grid.1x3`, `checkmark`, `line.3.horizontal`, forced to outlines | `square.and.pencil`, `tray`, `archivebox`, `checkmark.circle`, `books.vertical`; the system fills them |
| Edit, Focus, Export | symbol and words | symbol (on the Duo, labels with words leave the rail); the title stays for VoiceOver and the overflow menu |
| Done | plain check | the one prominent button, accent fill |
| See in graph | `circle.circle` | `point.3.connected.trianglepath.dotted`, the same as Graph in the Library |
| Random note | `arrow.clockwise` (reads as reload) | `shuffle` |
| Previous, next slip | `arrow.up`, `arrow.down` | `chevron.up`, `chevron.down` |
| Show the sequence (folded) | `chevron.backward` (reads as Back) | `list.bullet.indent` |
| Connections (folded) | `arrow.forward` | `link` |

**The rest.** `surface` is raised to #2A2622 in dark (it was the panel's own colour, so selected rows and cards vanished) and `edge` to #7A7265, still 3:1 on a field. `sel-row` marks the row you are on. Link types have their own colours in both modes (`link-supports`, `link-extends`, `link-example`), kept on the lines to the selected note, which also carry the type's symbol; untyped and sequence lines there are ink. The Library's typed characters are symbols. Coral is off list IDs, Random, See in graph, match strength and Discard. The colour blobs are gone from light mode. Continue is a solid button.

**Not compiled yet.** This was written without Xcode. The Swift files parse, and the colour sets come from a port of `make-colors.swift` that first reproduced the old ones byte for byte. Build it and check on a Duo: the rail's colours in light and dark (Back and the overflow button most of all), Done's fill, and the graph's symbols.
