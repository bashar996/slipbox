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
| `src/ui/Editor.jsx` | The note text editor: live Markdown, `[[` popover, its own undo |
| `src/App.jsx` | The design's `Component` logic (state and view models), adapted for local storage |
| `src/ui/*.jsx` | The design's template as JSX, with style values unchanged (`sx()` turns the CSS strings into style objects) |

## Writing and linking

- **Live Markdown.** A note's text shows its formatting as you type: `**bold**`, `_italic_`, `==highlight==`, `~~strike~~`, `` `code` ``, `# heading`, `- list`, `- [ ] task`, `> quote`. The markers show only on the line you're typing on. ⌘B, ⌘I and ⌘⇧H work, and the **Format** menu has the rest. The rules are `src/format.js`, a port of the iPhone's `Formatting.swift`, so both apps read a note the same way.
- **`[[` links.** Typing `[[` opens a list of notes (↑↓ to move, ↩ to pick, esc to close). “New note” files a note right after this one and links it.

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
