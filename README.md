# Slipbox

A slip-box (Zettelkasten) built on Sönke Ahrens' *How to Take Smart Notes*: capture fleeting thoughts, process them into permanent notes with Luhmann IDs, connect them, and write from what you already have.

| Folder | What it is | Status |
| --- | --- | --- |
| [`desktop/`](desktop) | The desktop app: Electron + React, notes stored locally in one JSON file | Working: all views, dark mode, macOS DMG builds, and sync across computers with Firebase ([setup](desktop/FIREBASE.md)). `cd desktop && npm install && npm start` |
| [`ios/`](ios) | The native iPhone app (designed for iPhone Duo), SwiftUI | `SlipboxCore` (data model and rules) done and tested; [app icon](ios/AppIcon) ready; the app itself is next (needs Xcode 27.1) |
| [`reference/`](reference) | The iPhone Duo handover: brief, prototype, logic, design tokens, screen renders | Reference only, not shipped |
| [`design/`](design) | The original Claude Design handoff: Smart Notes prototypes and the design chat | Reference only |

Backups move between the desktop and iOS apps unchanged: both use the same `{ app, version, exportedAt, d }` JSON format.
