# Slipbox for iPhone Duo: reference pack

Start with `HANDOVER.md`. It is the brief for building Slipbox as a native iOS app and it points into everything else here. Keep this folder in the repository as `reference/` and do not ship it in the app.

| Path | What it is |
| --- | --- |
| `HANDOVER.md` | The handover: scope, data model, domain rules, layout system, screen specs, visual design, localisation, services, build order with acceptance checks, open decisions |
| `prototype/Prototype.dc.html` | Source of the working prototype: markup plus one `Component` class with state, handlers and view models. Read it for behaviour and copy. It is not a standalone page; the live version is on the design canvas linked at the end of the handover |
| `logic/slipbox-core.js` | Pure functions and the sample data (`SEED`). Port function by function |
| `logic/slipbox-i18n.js` | English to Arabic dictionary (`D`), sentence patterns (`R`) and plural forms (`PL`, `AGOW`) |
| `design/tokens.json` | Every colour (light and dark), the type scale, spacing, radii, shadows, blur |
| `design/colors_and_type.css`, `design/bundle.css` | The CSS behind every `sb-*` component class |
| `design/README.md`, `design/Accessibility.md` | The Smart Notes design system's rules and its measured contrast pairs |
| `screens/designed/` | The ten designed screens across the four device postures |
| `screens/prototype/` | Renders of the running prototype. Prefix `c-` closed (outer display), `o-` open, `b-` book, `t-` tabletop, `d-` dark, `ar-` Arabic, `f-` assorted states |

The bar at the top of each prototype render ("Closed, Open, Book, Tabletop") is a prototype control for switching posture. It is not part of the app.

The renders were made in a desktop browser, not on a device. Treat system chrome in them (the control strip, sheets, the fold) as an imitation of what iOS provides, as section 6 of the handover explains.
