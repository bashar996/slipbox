A warm writing desk for thinking in notes. Warm paper grounds, ink-coloured text and one rust accent; panels are frosted glass floating over three soft colour blobs. The interface stays quiet so the reading and writing can be loud. Everything here is lifted from the Smart Notes (Slipbox) app, value for value.

## Principles

1. **Reading first.** Notes are set in Newsreader at a comfortable measure (680px, 18/1.62). Chrome is small Hanken Grotesk at 12.5–13.5px and recedes into `ink-3`, `ink-4` and `muted`.
2. **One accent, used sparingly.** Rust (`accent`) marks the current thing and the thing that needs you: the open note's ID, the selected node, a link without a reason, a destructive action. Everything else is ink on paper.
3. **Material tells type.** Fleeting notes are yellow slips (`hl`, `slip-rgb`), literature notes carry blue (`blue`, `blue-bg`), permanent notes are plain ink with a Luhmann ID. Status never relies on colour alone: there is always a word, count or glyph.
4. **Glass, not boxes.** Surfaces are translucent paper with backdrop blur and a hairline of light (`--glass`). Depth comes from blur and a top inset highlight, not from heavy shadows.
5. **Quiet motion.** Things rise 6px and settle. Nothing bounces. All of it switches off under reduced motion.

## Content

- Voice: a calm coach. Short, plain sentences in second person, with method baked in: “Don't polish it. Just catch it.”, “State it as a claim”, “Why is this link interesting?”, “Fleeting notes are reminders, not knowledge.”
- Sentence case everywhere; small-caps labels are uppercase by CSS, not by typing capitals.
- Buttons say what happens, with the result when it matters: “File as 2a3”, “Answer as 2a1a”, “Save to inbox”, “Download backup (.json)”.
- Empty states are one italic Newsreader line plus a next step: “Inbox zero.” / “Go read something. Press N when a thought arrives.”
- Toasts are past tense and short: “Filed as 2a3.” No exclamation marks, no emoji.
- IDs are always in JetBrains Mono, never translated into words.

## Colour

Tokens come in two themes, `light` first. Values are the app's; see the Colors view and the Accessibility section for every pair.

- **Ink scale:** `ink` (primary text, primary button), `ink-1` (long reading text in drafts), `ink-2` (hover on ink fills only), `ink-3` (secondary controls, labels), `ink-4` (supporting copy, metadata), `muted` (small-caps labels, counts, list IDs, placeholders, × glyphs), `faint` (decorative marks only — island borders, the saving dot; never text).
- **Surfaces:** `bg` is the page; `paper` is the label colour on ink fills; `paper-2` rings small dots; `card` fills graph nodes; `surface` is solid fields and selected cards. Panels are not a token: they are `rgba(var(--paper-rgb),.86)` (main), `rgba(var(--paper-rgb-2),.55)` (side) and `rgba(var(--side-rgb),.5)` (sidebar) over `bg`.
- **Rules:** `rule` for field and card borders, `rule-2` for the stronger dashed candidate; inside panels use ink alpha: `.07` header lines, `.08` section dividers, `.12–.16` control outlines, `.25` dashed adders.
- **Accent:** `accent` for the active state and primary emphasis, `accent-ink` for link hover and error-banner text. Text on an accent fill is `surface` — white in light, near-black in dark.
- **Semantic:** `hl` (highlighter: slips, inbox counts, toast actions), `blue`/`blue-bg` (literature, sources), `green` (synced, done), `gold` (offline, waiting, bridges). Gold and green are marks, not text, in light.
- **Blobs:** `blob-1`, `blob-2`, `blob-3` — three radial discs (680, 760, 600px) behind everything. They are the only gradients in the system.

### The RGB-triplet pattern

Colours that are used with alpha also exist as a bare triplet, so one variable drives any opacity: `rgba(var(--ink-rgb),.12)`. The triplets live in `components/bundle.css` (and `colors_and_type.css`) for both themes: `--glass`, `--ink-rgb`, `--paper-rgb` to `--paper-rgb-5`, `--side-rgb`, `--side-rgb-2`, `--rule-rgb`, `--shadow-rgb` to `--shadow-rgb-3`, `--accent-rgb`, `--slip-rgb`, `--hl-rgb`, `--gold-rgb`, `--green-rgb`, `--blue-rgb`, `--blue-bg-rgb`. `--glass` is the light that frosted panels are made of: white in light, `46,43,39` in dark. Write new alpha colours this way; never hard-code an rgba.

Recipes used across the app:

| Use | Recipe |
| --- | --- |
| Main reading panel | `rgba(var(--paper-rgb),.86)` · border `rgba(var(--glass),.78)` |
| Side panels, list panels | `rgba(var(--paper-rgb-2),.55)` · border `rgba(var(--glass),.62)` |
| Sidebar, rail | `rgba(var(--side-rgb),.5)`; drawer `rgba(var(--side-rgb-2),.95)` |
| Frosted control | `rgba(var(--glass),.55)` → hover `.8` |
| Selected row | `rgba(var(--glass),.72)` (tree and rail `.75`) |
| Hover wash on transparent controls | `rgba(var(--ink-rgb),.05)`; palette selection `.06` |
| Fleeting slip | `rgba(var(--slip-rgb),.85)` |
| Accent wash | `rgba(var(--accent-rgb),.07)` inline link · `.06` danger hover · `.1` badge |
| Scrim | `rgba(var(--ink-rgb),.16)` palette/capture · `.18` settings · `.2` drawer · `.22` confirm |
| Toast | `rgba(var(--ink-rgb),.88)` with `paper` text |

## Type

Three families, each with one job. Fonts load from Google Fonts (`@import` at the top of `bundle.css`).

- **Newsreader** (`serif`) — anything you read or write: `display` 500 34/1.1 −.01em, `note-title` 500 32/1.15 −.01em (26 mobile, 36 focus), `view-title` 500 30/1.15, `sheet-title` 500 24, `step-title` 500 22/1.25, `section-title` 500 19, `body-reading` 400 18/1.62 (17 mobile, 19.5 focus), `body-list` 16/1.5, `slip` 15/1.35, and italics for `reason` 14/1.35, `prompt` 16/1.4 and `empty-state` 17/1.5.
- **Hanken Grotesk** (`sans`) — anything you operate: `ui-heading` 600 15, `ui-body` 13.5/1.5, `ui` 13, `ui-button` 600 13 (600 12.5 small, 500 12.5 ghost, 600 14 large), `caption` 12.5/1.45, `field` 14 (16 on phones), `tab-label` 500 10.5.
- **Small-caps label** — 600 10.5px, letter-spacing .08em, uppercase, `muted`. The section label everywhere (“BACKLINKS · 2”). Project kinds use .06em; the Permanent tag 600 10px .07em.
- **JetBrains Mono** (`mono`) — anything you identify: `id-lg` 600 14 (open note, accent), `id` 600 11.5, list IDs 500 11–11.5, `badge` 600 11, `kbd` 500 10.5, `meta` 500 11.

Rules: a note's claim is always Newsreader; never set body copy in Hanken. Italic Newsreader is reserved for voice — reasons, prompts, empty states and book titles. Don't add weights: 400/500 for Newsreader, 400–700 for Hanken, 500/600 for mono.

## Spacing and layout

Spacing values are the app's own (`space-1` … `space-56`), not snapped to a grid. Shell: 14px padding and 14px gaps between panels (10px under 900, 8px under 640). Columns at 1180+: sidebar 252px (rail 60px) · main · right panel 300px; Inbox and Projects use 320px · main. Page padding 40px 56px 36px (28 28 32 under 900, 22 18 28 under 640). Reading measure 680px, 720px in focus. Side panels pad 20px 18px with 22px between sections; sections stack at 8–10px.

Breakpoints (`bp-*`): **1180** — the right panel stacks under the note and the outer column scrolls; **900** — the sidebar becomes a drawer behind a tablet header, no rail; **640** — the tab bar appears, modals become bottom sheets, Capture becomes home, toasts sit 86px up.

## Surfaces, borders, shadows, radii

- Every panel is glass: a translucent fill, `blur-panel` (24px) with saturate(150%) for side surfaces, `blur-modal` (28px, saturate 160%) for overlays, a 1px `--glass` border and an inset 1px top highlight.
- Shadows are soft and warm in light (`shadow-panel`, `shadow-side`, `shadow-modal`…, built on `--shadow-rgb`). **In dark, separate surfaces with borders, not shadows:** the dark `--glass` border (`46,43,39`) and `rule` do the work; dark shadow values are black and only add depth.
- Radii grow with size: 4 badges/keys, 5 checkboxes, 6 slips and small selects, 8 buttons and rows, 10 primary buttons/fields/cards, 12 banners and tabs, 14 chips/checklist/toast, 18 side panels and the palette, 20 main panels and modals, 22 sheet tops, 24 the sign-in card, 50% avatars and dots.
- Layers (`z-*`): blobs 0 · main 1 · sticky header 2 · account menu 5 · drawer scrim 25 · sidebar 30 · capture 50 · settings 52 · palette/split 55 · confirm 60 · toast 70.

## Motion

- Hover and colour changes .18s ease; shadows and opacity .2s; press `scale(.97)` over .12s.
- Enter with `rise` (opacity 0 → 1, translateY 6px → 0): menus and the palette .18s, modals, sheets and toasts .2s, views .3s, the open note .35s, sign-in .4s. Scrims `fade` .15s (drawer .2s).
- View changes, sidebar collapse ⇄ rail and focus mode run inside a view transition named `main`: group .38s `cubic-bezier(.2,.75,.2,1)`, old view out .18s (−4px), new view in .34s after .04s (+8px, scale .995).
- The theme switch crossfades the root over .3s through `document.startViewTransition`, skipped when reduced motion is on.
- Inbox slips stagger 35ms each (max 8); graph nodes glide .4s; the dictation button pulses 1.4s while listening.
- `prefers-reduced-motion: reduce` collapses every animation and transition to .01ms, with no delay. Never add motion that ignores it.

## States

Same vocabulary for every control:

- **On a highlighted slip (`hl`):** small text is `ink-3`, never `muted`, `ink-4` or `accent`.
- **Hover:** ink fills → `ink-2`; transparent controls → `rgba(var(--ink-rgb),.05)`; glass controls → a stronger glass alpha (.5 → .8); rows → `rgba(var(--glass),.5–.55)`; slips lift 1px.
- **Active:** `scale(.97)` on press.
- **Focus:** 2px solid `accent` outline at 2px offset (5.6:1 light, 5.9:1 dark), on every focusable element, inputs included.
- **Selected / current:** ink fill with paper text (segments, pressed toggles, coaching cards, chips) or a glass .72–.75 fill with 600 weight (nav rows, tree rows, tabs, projects); accent for the selected ID or node.
- **Disabled:** opacity .35, `cursor: not-allowed`.
- **Needs attention:** accent text, accent border at .45, or a small accent dot — always beside words.

## Iconography

There is no icon font and no SVG set. The app uses Unicode glyphs in the UI face: ▱ inbox, ✓ review, ▤ slip-box, ◎ graph, ¶ literature, § sources, # index, ✎ projects/capture, ⌕ search, ≡ more, ☰ menu, + new, × remove/close, ⋯ more actions, ↻ random, → link, ↑ ↓ sequence, ● dictate, ▲ ▼ reorder, « collapse. The Slipbox mark is drawn in CSS (`sb-mark`): a 22 × 16 box with a 1.5px ink border, a 4px top edge and 3px radius. Glyphs inherit the text colour; icon-only buttons carry an `aria-label`. No emoji, ever.

## Using the system

- Load `tokens.css`, then `components/bundle.css`, then `components/bundle.js` (namespace `Slipbox`). Components are classes (`sb-btn`, `sb-panel-main`, `sb-slip`…); states are ARIA attributes (`aria-pressed`, `aria-checked`, `aria-current`, `aria-selected`, `aria-invalid`).
- Outside this system, `colors_and_type.css` carries both themes, the triplets, the scales and the type scale (`.t-note-title`, `.t-small-caps-label`…) in one file.
- Put the theme script first in `<head>` (see Theming) so the page never flashes the wrong theme.

## Do

- Do keep one accent on screen per job: the current item and the one primary action.
- Do write text on rust in `surface`, which is dark in dark mode.
- Do pair every colour signal with a word, count or glyph (sync dot + “Synced”, accent ID + “going stale”).
- Do give every control a 44px hit target under 640px (`sb-btn--touch`; tabs are 52px).
- Do build new alpha colours from triplets: `rgba(var(--accent-rgb),.07)`.
- Do separate dark surfaces with the glass border and `rule`.
- Do set notes in Newsreader and IDs in JetBrains Mono.

## Don't

- Don't introduce a second accent or recolour rust for emphasis; use weight, size or ink instead.
- Don't put white text on the accent in dark mode.
- Don't use `faint`, `gold`, or light-mode `green` for text people must read.
- Don't add gradients beyond the three background blobs, and don't put the blobs inside panels.
- Don't use emoji, and don't add an icon set beside the glyphs.
- Don't build cards with a coloured left border. The 2px accent rule beside “Answering: …” marks a quotation only and stays on that one line.
- Don't use shadows to separate surfaces in dark mode.
- Don't snap the app's spacing to a 4/8 grid; 9px, 11px and 14px are deliberate.

## Intentional additions

The app defines no hover for some controls; these use the system's existing hover values rather than new ones: segments and coaching cards (ink .05 wash / glass .85), chips, candidates and tabs (glass .8 / .45), field borders (`rule-2`), the bare × (`ink-3`), checkboxes (`ink-3` border), graph nodes (accent .35 ring) and the accent button (`accent-ink`, the same pairing as link hover). Text fields get the app's global focus ring, which the app's inline `outline:0` hid. `[data-theme="system"]` resolves through a media query in `colors_and_type.css` for hosts that set the attribute literally.

## Accessibility fixes over the app

Where the app missed the contrast floor, the system departs from it: the focus ring is solid `accent` instead of `rgba(var(--accent-rgb),.55)`; placeholders, × glyphs and broken-link IDs use `muted` instead of `faint`; small text on a highlighted slip uses `ink-3`; the ‘going stale’ age uses `accent-ink`; and `shadow-ink-button` and `shadow-toast` are `none` in dark, where the app showed a light glow. Everything else is the app's value.
