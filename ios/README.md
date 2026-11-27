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

56 tests in 8 suites, all passing on Swift 6.4.3:

- **M2:** every row of the M2 table.
- **M3, logic half:** a backup made by the web app imports as the same box; an export → import → export round trip is identical apart from `exportedAt`; deleted IDs stay reserved after reload.
- **Rule halves of M5, M6, M8:** checks on 2a1; `[[3c]]` added once; split to 2a1a; deleting 2a and undoing; the status line in order; filing as 2a3; discard and undo; 281/601 characters; L-51; Develop; source and index errors; the gap and bridge; Markdown identical to the web app.

`Tests/make-fixtures.cjs` rebuilds the fixtures (a web-app backup and the web app's Markdown) from `reference/logic/slipbox-core.js`, at the same fixed clock the tests use.

## Not done yet: needs Xcode 27.1 and the Duo simulator

M1 (the Xcode project, fonts, colour assets, String Catalog, the five tabs on the strip) and everything with a screen: M4 to M10 and the store half of M3 (force-quit survival). The handover asks for the iOS 27 APIs to be confirmed in the SDK first (section 12), which can only happen in Xcode.
