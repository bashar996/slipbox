# Slipbox iPhone app icon

The Slipbox mark (the index-card drawer from the desktop app and the sidebar logo), drawn for iOS:

| File | What it is |
| --- | --- |
| `../Slipbox/Slipbox/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png` | Light (the default): warm paper with the peach and sage glows. 1024 × 1024, no transparency, as the App Store requires |
| `../Slipbox/Slipbox/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-Dark.png` | Dark appearance: transparent background (iOS supplies the dark one), lighter cards and drawer, the dark-theme accent on the tab |
| `../Slipbox/Slipbox/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-Tinted.png` | Tinted appearance: greyscale on transparent, for iOS to colour with the person's tint |
| `../Slipbox/Slipbox/Resources/Assets.xcassets/AppIcon.appiconset/Contents.json` | The single-size iOS icon set with the dark and tinted variants |
| `source/*.svg` | The editable sources |

The squares are full bleed with no rounded corners: iOS applies its own mask.

**In the app:** the rendered icons live in the app's asset catalog, as `AppIcon` (the name `project.yml` sets), so the next build shows them. This folder holds only the sources.

**Liquid Glass icons:** Xcode's **Icon Composer** can build a layered `.icon` file instead. Import `source/AppIcon.svg`, or split it into its background, cards and drawer groups as layers. Check the result on the iPhone Duo simulator's home screen before switching.

**To change it:** edit the SVGs, then run `node render.cjs` (needs `playwright-core` and a Chromium; set `CHROMIUM_PATH`). Afterwards, remove the alpha channel from the light `AppIcon.png`, for example with `python3 -c "from PIL import Image; p='../Slipbox/Slipbox/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png'; Image.open(p).convert('RGB').save(p)"`.
