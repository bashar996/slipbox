# Accessibility

Floors: text 4.5:1 (3:1 at 24px+, or bold 19px+); control borders, focus rings and meaningful icons 3:1; hit targets 44 × 44px under 640px. Glass grounds are measured as their fill over `bg` (main panel `rgba(var(--paper-rgb),.86)` = #FAF8F3 light, #1F1D1A dark).

## Text pairs that pass

| Pair | Light | Dark |
| --- | --- | --- |
| `ink` on `bg` · main glass · `surface` · `hl` | 13.8 · 15.8 · 16.8 · 13.1 | 14.8 · 13.5 · 11.8 · 7.8 |
| `ink-1` on main glass | 13.5 | 12.3 |
| `ink-3` on main glass · `surface` | 8.8 · 9.4 | 9.4 · 8.2 |
| `ink-4` on main glass · `surface` | 6.5 · 6.9 | 7.5 · 6.5 |
| `muted` on `bg` · main glass · `surface` | 4.7 · 5.4 · 5.7 | 6.8 · 6.2 · 5.4 |
| `accent` on `bg` · main glass · `surface` | 4.9 · 5.6 · 6.0 | 6.4 · 5.9 · 5.1 |
| `accent-ink` on main glass · error banner | 8.0 · 7.1 | 7.8 · 7.0 |
| `blue` on `blue-bg` (SRC) | 7.2 | 6.7 |
| `paper` on `ink` (primary button) · on `ink-2` (hover) | 14.7 · 11.5 | 14.1 · 11.8 |
| `surface` on `accent` (accent button) · on `accent-ink` (hover) | 6.0 · 8.5 | 5.1 · 6.8 |
| `paper` on toast · `hl` action on toast | 10.3 · 9.2 | 11.2 · 6.1 |
| `ink` on slip · `ink-4` on slip | 14.3 · 5.8 | 8.7 · 4.8 |
| `ink-3` on offline banner · `ink-1` on clean state | 7.9 · 12.4 | 7.1 · 10.8 |

**Never:** white on `accent` in dark measures 2.87:1. Text on rust is `surface`.

## Fixed in the system (the app's values missed)

| Pair | App | System now | Light | Dark |
| --- | --- | --- | --- | --- |
| Focus ring on glass | `rgba(accent,.55)` — 2.5 / 2.7 | solid `accent` | 5.6 | 5.9 |
| Placeholders, × glyphs, broken-link IDs | `faint` — 2.8–3.5 / 3.4–4.2 | `muted` (on glass · surface) | 5.4 · 5.7 | 6.2 · 5.4 |
| Capture-field placeholder on `hl` | `faint` — 2.7 / 2.2 | `ink-3` | 7.3 | 5.4 |
| Selected slip's origin and age on `hl` | `ink-4` — 5.3 / 4.27 | `ink-3` | 7.3 | 5.4 |
| ‘Going stale’ on a slip | `accent` — 5.1 / 3.75 | `accent-ink` | 7.2 | 5.0 |
| ‘Going stale’ on a selected slip (`hl`) | `accent` — 4.6 / 3.36 | `ink-3` + the words “going stale” | 7.3 | 5.4 |
| Light glow under the ink button and toast in dark | `rgba(ink,.18 / .28)` | `none` — borders separate | — | — |

## Marks, not text — passing as marks

| Colour | Light | Dark | Rule |
| --- | --- | --- | --- |
| `faint` | 3.0–3.5 on glass | 3.4–4.2 | Island borders, the saving dot, the → between IDs. Never text. |
| `green` | 3.2–3.9 | 6.5–8.1 | The review ✓ and synced dot. Not for words in light. |
| `gold` | 2.0–2.4 | 7.3–9.2 | Offline and waiting dots, bridge borders — always beside a word or count. |

## Still below the floor

| Pair | Light | Dark | Note |
| --- | --- | --- | --- |
| Field border `rule` vs `surface` | 1.45 | 1.22 | Kept as the app has it. A 3:1 field border would need `faint` (3.5 / 3.4) — a visible change to every field, not applied. |

## Other rules

- Status is never colour alone: sync dot + word, accent ID + “going stale”, count badges with numbers, edges in the graph differ by dash pattern (solid · 5/4 dash · 1.5/5 dot) as well as colour.
- Every icon-only button has an `aria-label`; glyphs are text, not images.
- States are exposed as ARIA: `aria-current` for the current view, note, project and tab; `aria-pressed` for toggles; `role="radiogroup"` / `aria-checked` for segmented controls and coaching cards; `aria-selected` in the palette and slip list; `aria-invalid` on fields; `role="status"` on toasts; `role="alertdialog"` on confirms.
- Hit targets under 640px: tab buttons 52px tall, header buttons 44 × 44, sheet and save buttons ≥44px (`sb-btn--touch`), mobile capture buttons 52px. Desktop controls may be 32–40px.
- Motion respects `prefers-reduced-motion: reduce` everywhere, including the theme crossfade.
- Keyboard: ⌘K palette, N capture, F focus mode, `[` collapse sidebar, Esc closes overlays, ↑↓ ↵ in the palette.
