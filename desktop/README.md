# Slipbox (desktop)

A slip-box for smart notes, after Sönke Ahrens' *How to Take Smart Notes*. This is the Electron build of the **Smart Notes v2** design in `../project/`, without accounts: everything lives in one file on your computer.

## Run it

```bash
cd desktop
npm install
npm run dev      # Vite + Electron with hot reload
npm start        # production build, then open it in Electron
npm run dist     # installers for the current OS, written to release/ (dmg/zip, nsis, AppImage/deb)
npm run test:unit   # the sync merge rules
npm run test:sync   # two copies of the app syncing through the Firebase emulators (needs Java)
npm test         # build, then end-to-end tests in Electron: smoke.mjs and features.mjs (on headless Linux: xvfb-run -a npm test)
npm run icon     # re-render build/icon.png from build/icon.svg (electron-builder makes .icns/.ico from it)
```

## Sync

Sign in under **Settings → Account & sync** (Google, an email link, or email and password) to keep the same slip-box on every computer. It needs a Firebase project: see [FIREBASE.md](FIREBASE.md). Without one, the app works on one computer as before.

## Where notes are stored

`slipbox.json` in the app's data folder (Settings → *Show in folder*, or **File → Show Data File**):

- macOS: `~/Library/Application Support/slipbox/`
- Windows: `%APPDATA%\slipbox\`
- Linux: `~/.config/slipbox/`

Each save writes a temp file and renames it into place, and the previous version is kept as `slipbox.json.bak`. If the main file is damaged, it's moved aside (never deleted) and the backup is restored. Only one copy of the app runs at a time, so two windows can't overwrite each other. Set `SLIPBOX_DATA_DIR` to use a different folder.

## Layout

| Path | What it is |
| --- | --- |
| `electron/main.cjs` | Window, menu, single-instance lock, file storage, native save dialogs |
| `electron/preload.cjs` | The narrow `window.slipbox` bridge (load, save, saveFile, reveal, menu events) |
| `src/core.js` | The design's `slipbox-core.js`: Luhmann IDs, graph layout, review, Markdown export, sample data |
| `src/format.js` | Live Markdown and `[[` rules, shared with the iPhone (`ios/SlipboxCore` Formatting.swift) |
| `src/suggest.js` | Suggested links (port of `Suggest.swift`) |
| `src/highlights.js`, `src/pdfRead.js` | Kindle, Readwise and PDF highlight import (port of `Highlights.swift`; pdf.js reads PDFs) |
| `src/graphFilter.js` | Graph filters (port of `applyGraphFilter` in `Graph.swift`) |
| `electron/capture.cjs` | Capture from anywhere: global shortcut, floating panel, menu bar extra, Dock drops |
| `src/ui/Editor.jsx` | The note text editor: live Markdown, `[[` popover, its own undo |
| `src/App.jsx` | The design's `Component` logic (state and view models), adapted for local storage |
| `src/ui/*.jsx` | The design's template as JSX, with style values unchanged (`sx()` turns the CSS strings into style objects) |

## Writing and linking

- **Live Markdown.** A note's text shows its formatting as you type: `**bold**`, `_italic_`, `==highlight==`, `~~strike~~`, `` `code` ``, `# heading`, `- list`, `- [ ] task`, `> quote`. The markers show only on the line you're typing on. ⌘B, ⌘I and ⌘⇧H work, and the **Format** menu has the rest. The rules are `src/format.js`, a port of the iPhone's `Formatting.swift`, so both apps read a note the same way.
- **`[[` links.** Typing `[[` opens a list of notes (↑↓ to move, ↩ to pick, esc to close). “New note” files a note right after this one and links it.

- **Link types.** A link can say how it relates: Supports, Contradicts, Extends or Example. The type is optional; the written reason is still required, and old links stay untyped. Colour *and* line style carry the type everywhere (side panel, map, graph), so it never rests on colour alone. Sync carries the type (`src/sync/model.js` matches `Sync.swift`).
- **Drag to link.** Drag a note from the sidebar, a link card or the map onto the open note, or onto the editor to write `[[id]]`. The keyboard and menu twin: right-click a note (or press the context-menu key) → **Link 2a1 to …**.

## Reading, sorting, capturing

| Feature | Mouse | Keyboard / menu twin |
| --- | --- | --- |
| **Side panel** — Links, Map, Suggested | the switch above the panel | the switch is a radio group (arrow keys) |
| **Split view** — two notes side by side | ⌘-click a link, or the ⇆ on a link card; drag the divider | Layout: Single / Split; right-click → Open Beside; ←/→ on the focused divider |
| **Face-off** — two contradicting notes | “Resolve” on the pill | the pill is a button; Esc closes |
| **Inbox Sort** — file slips before writing | drag slips onto a branch in the tree | select slips (⇧/⌘ for several), right-click → Sort under… |
| **Capture from anywhere** | menu bar extra; drop a .txt/.md/.webloc/.pdf on the Dock icon | ⌥Space (⌃⇧Space on Windows/Linux) opens a floating panel; on a Mac it notes the frontmost Safari/Chrome page |
| **Highlights import** | drop a file on the sheet | File → Import Highlights… (⌘⇧I): My Clippings.txt, a Kindle notebook export, a PDF with highlights, or Readwise |
| **Graph filters** | chips beside the graph | the chips are buttons; nodes take Tab, Enter opens, Space selects |

Notes on capture and import:
- The Readwise token is checked against Readwise, then stored encrypted with the OS keychain (`safeStorage`); only the main process reads it.
- Reading the browser's page needs the Automation permission the first time (System Settings → Privacy & Security → Automation).
- Dropping text or a link straight on the Dock icon needs native code; files work.
- Nothing becomes a permanent note without your own words: sorting only presets where a slip will be filed when you process it.

## Differences from the design prototype

- **No accounts.** There's no sign-in, sign-out or delete-account step. The account chip shows your name (taken from your OS user, editable in Settings) and save status ("Saved on this computer" / "Saving…" / "Couldn't save").
- **Sample slip-box.** It's offered on the empty start screen and in Settings, instead of on the sign-in screen.
- **No voice capture.** Electron has no speech-recognition service, so the mic buttons are hidden.
- **No offline banner,** because there's no server. The "couldn't save" banner, with its backup button, remains.
- **Native saving.** Backups and Markdown exports open a native Save dialog. Menu items cover capture (⌘/Ctrl+N), search (⌘/Ctrl+K), backup (⌘/Ctrl+⇧S), settings (⌘/Ctrl+,), sidebar (⌘/Ctrl+\\) and focus (⌘/Ctrl+⇧F). The in-app keys (N, F, /, [, Esc) work as designed.
- **Two layout fixes.** On wide windows the panels now fill the window height; before, a short note or the graph left the panels half-height. The sidebar's sequence list now scrolls instead of running under the profile chip.
- **Lighter motion.** The design's View Transitions snapshot the frosted-glass panels and stutter. Instead, views fade in (opacity only) while their content settles 6px, the sidebar collapses by animating the grid column, and only the visible screen is recomputed on each change.
- **macOS title bar.** The title bar is hidden: the window buttons sit on the app's own background in a 38px strip that drags the window. Windows and Linux keep the native bar.
- **Bundled fonts.** Newsreader, Hanken Grotesk and JetBrains Mono ship with the app, so it looks the same offline.

## Lamplight dark theme (Dec 19)

The same Lamplight pass as the iPhone app, a style change only.

- **Palette.** The dark block in `src/styles.css` (used for Dark and for System when macOS is dark): window #141210, panels #1C1A17, cards #24201C with a #3A352E hairline, field edges #6E675B, text #EEE8DC / #B9B1A3, placeholders #9A9284, one accent #E8795C with #1A1310 on it. No glow, yellow, olive, gold or blue in dark. New tokens in both modes: `--edge`, `--off-fill` / `--off-label`, `--sel-fill` / `--sel-label`, `--nav-on`, `--graph-seq`.
- **Type.** IDs and metadata are Hanken Grotesk semibold with tabular figures. Only `code` typed in a note stays in JetBrains Mono.
- **Components.** Primary buttons are the accent (`.sb-primary`); disabled ones are a dashed outline with a readable label. Discard is outlined in the accent. The slip being processed is a quote card (coral “, Newsreader, the source under a hairline with a book symbol), and the blue SRC tag is that same book symbol. Step numbers are 28px rings. Inbox and Review counts are accent badges.
- **Graph.** Sequence lines #8C8477, untyped links #6E675B, lines to the selected note in the accent; typed links keep their colours. Filter chips use the selected fill.
- **Light mode** follows the same rules on the warm paper with accent #B23A22; the quote card has no yellow fill.

## Lamplight, finished (Jan 2)

The same fixes as the iPhone app (see `ios/README.md`), no change to what anything does.

- **Icons.** One drawn family in `src/ui/icons.jsx` replaces the typed characters (▱ ▤ ¶ § ◎ ⌕ ϟ ❐) in the sidebar, the collapsed rail, the inbox and the toolbars. The sidebar rows have them too.
- **Colour.** `--sel-row` marks the note you are on. `--surface` is raised to #2A2622 in dark and `--edge` to #7A7265. Link types have their own colours (`--link-supports`, `--link-extends`, `--link-example`). Untyped and sequence lines to the selected note are ink. Coral is off link IDs, See in graph and Discard.
- **Light mode** has no colour blobs behind the panels.
- **Continue the thought** is a solid button.
