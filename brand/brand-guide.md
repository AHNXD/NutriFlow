# NutriFlow brand guide

The NutriFlow (نيوتري فلو) identity: one mark, a two-language wordmark,
and the same colours and type as the app. Everything in this folder is
generated from hand-written SVG by `tools/build_brand.py`; do not edit
the output files by hand.

![The chosen logo at every size and colour](preview.png)

## The mark

The mark is the Arabic letter **nun (ن)**, the first letter of نيوتري: a cup
with the calligrapher's diamond-shaped dot (nuqta) above it. Latin readers
see a bowl with a portion above it. Both readings fit a nutrition app, and
neither is an apple, a leaf, cutlery or a heart.

- It is drawn on a 48 x 48 grid. The arms are 8 units wide and the bottom
  of the cup is 9.5 units, slightly heavier, the way a pen writes a nun.
  At 24 px the arms land on whole pixels (4 px). The dot is a 16-unit
  diamond with its corners on the pixel grid.
- The mark is symmetrical, so it is never mirrored for right-to-left
  layouts. Only the lockup changes order.
- It was chosen over two other concepts by an independent judge (see
  `docs/decisions.md`, Step 5). Those concepts are kept in
  `concepts/wave/` and `concepts/closing-ring/`, each with the same file
  set and a `preview.png`.

## Files

| Folder | What | Variants |
|---|---|---|
| `logo/mark-*.svg` | the mark alone, 48 x 48 | light, dark, mono, mono-reverse |
| `logo/wordmark-*.svg` | "NutriFlow" over "نيوتري فلو", centred | same four |
| `logo/wordmark-en-*.svg`, `logo/wordmark-ar-*.svg` | one name only | same four |
| `logo/lockup-horizontal-*.svg` | the mark, then English over Arabic (left-to-right layouts) | same four |
| `logo/lockup-horizontal-rtl-*.svg` | Arabic over English, then the mark on the right (Arabic layouts) | same four |
| `logo/lockup-stacked-*.svg` | the mark above both names, centred | same four |
| `icon/app-icon.svg` | 1024 px square app icon with no transparency (iOS, stores) | — |
| `icon/app-icon-rounded.svg` | the same with rounded corners (launch screens, macOS) | — |
| `icon/adaptive-foreground.svg`, `icon/adaptive-monochrome.svg` | Android adaptive icon layers | — |
| `png/` | PNG exports: 512 px marks, lockups, 1024 px app icon, the misuse sheet | — |

What the variants mean:

- **light**: for light backgrounds (paper `#F3F7F5` or white). The whole
  mark, dot included, is Forest.
- **dark**: for dark backgrounds (night `#0B1110` or darker): a near-white
  mark with the green dot.
- **mono**: one colour, ink `#0B1210`. Use it for faxes, stamps, one-colour
  print and embossing.
- **mono-reverse**: one colour, white. Use it on photos or on any
  saturated colour.

The wordmark is Alexandria SemiBold (600), turned into outlines, so the
files render the same everywhere without the font installed.

## Colour

There is no blue anywhere in the brand. The identity is one green and one
companion:

- **Green `#2FD8A0`** is the brand's primary colour. It is the colour the
  app's theme has always used (its `accent` slot), and its value never
  changes.
- **Forest `#1A7053`** is its companion: the green's own hue (160°), deeper.
  The green is only 1.7:1 on paper, so on light backgrounds Forest carries
  the brand.

**Single source.** Every colour comes from one file,
`nutri_flow/tool/palette_seeds.json` (green, companion, paper, ink, the four
macro colours, danger). `nutri_flow/tool/gen_ink_palettes.py` turns it into
the app palette (`lib/theme/ink_palettes.dart`) and the PDF palette
(`NutriFlow-backend/app/pdf_palettes.py`); `tools/build_brand.py` imports the
same generator, so the logo files, app icons, launch screens, the web
manifest and the PDF mark use exactly the palette's values.
`nutri_flow/test/theme/brand_test.dart` fails if any of them disagree with
the seed file, and it fails on any blue in a logo, icon or concept file.

| Role | Hex | Palette slot | Where it goes |
|---|---|---|---|
| Green | `#2FD8A0` | `accent` (dark `primary`) | the dot on dark backgrounds and on the Forest tile; primary actions in dark mode (ink text); the secondary (accent) fill in light mode (ink text) |
| Forest | `#1A7053` | `companion`, `brand` (light `primary`) | the whole mark on light backgrounds; the app icon and launch tile; brand tiles; primary actions in light mode (white text); the PDF header band; secondary fills in dark mode (white text) |
| Ink | `#0B1210` | light `ink` | the wordmark on light; the mono logo; text on the green |
| Paper ink | `#F7F9F8` | dark `ink` | the mark and the wordmark on dark |
| White | `#FFFFFF` | `onCompanion` | the mark on the Forest tile and the PDF band; text on Forest; mono-reverse |
| Paper | `#F3F7F5` | light `canvas` | light backgrounds and the light launch screen |
| Night | `#0B1110` | dark `canvas` | dark backgrounds and the dark launch screen |

The neutrals (paper, ink, night and every surface, line and muted text
derived from them) are slightly green-tinted greys, hue 120–180° (near-neutral).
They replaced the blue-tinted greys of the first palette at the same
lightness: each surface keeps its old contrast step, so every text pair
kept its ratio within 0.07 (none went down).

Contrast (WCAG ratio) of the pairs the brand uses:

| Pair | Ratio | Use |
|---|---|---|
| Forest on paper / on white | 5.57 / 6.02 | the light logo |
| White on Forest | 6.02 | buttons, tiles, the PDF header |
| Ink on the green | 10.33 | dark-mode primary buttons, light-mode accent fills |
| Green on night | 10.39 | the dark logo's dot, dark-mode actions |
| Paper ink on night | 18.02 | the dark logo |
| Ink on paper | 17.54 | the wordmark on light |
| Green on Forest | 3.28 | the dot on the app icon and the PDF band (graphics only, never text) |
| Forest on night | 3.16 | dark-mode secondary fills (with white text, 6.02) |
| Green on paper | 1.70 | never used |

Rules:

- **No green on light backgrounds.** The green is only 1.7:1 on paper, so
  on light backgrounds the whole mark, dot included, is Forest, and the
  green never carries text there. The app follows the same rule: its
  light-mode primary is Forest with white text, and the green appears in
  light mode only as a fill with ink text.
- **No Forest mark on dark backgrounds.** It is only 3.2:1 on night, which
  is too weak for a mark. Use the dark variant: paper ink with the green
  dot. In dark mode the green is the primary action (ink text) and Forest
  is a secondary fill (white text).
- **Green on Forest is for graphics only** (3.28:1): the dot on the app
  icon and on the PDF header. Numbers on Forest use the lighter green
  `onBrandAccent` (`#A2EED5`, 4.51:1).
- **Keep accent colour to about a tenth of a screen** (60-30-10). The brand
  pair goes on the primary action, the active item and the logo, never on
  large background fills. The exception is the brand tile and the brand
  PDF cover, which are deliberate brand moments.
- The macro colours (protein `#F0654A`, carbs `#F2B233`, fat `#E8508F`,
  fiber `#8DBF3A`) and danger `#D8432F` are data and status colours. They
  never appear in the logo. They stay clearly apart from the brand pair
  (CIEDE2000 at least 20, the closest being fiber against the green;
  `test/theme/ink_palettes_test.dart` keeps every macro at least 30 CIE76
  units from the green, Forest and each other).
- The PDF's per-plan colour themes (emerald, ocean, sunset and so on) are a
  document colour the dietitian picks, not the identity. The brand PDF
  layout (Fresh Ink) ignores them and always uses the brand pair.

## Type

| Use | Face | Weight |
|---|---|---|
| Wordmark (both scripts) | Alexandria | 600 |
| Display, titles, every number | Alexandria (variable) | 600-700 |
| Body text and labels | IBM Plex Sans Arabic | 400 / 600 |

- The app uses three weights: 400, 600 and 700. No weight goes above 700.
  The hero title was 800 and is now 700 (Step 5).
- The app's sizes are 13 / 16 / 20 / 28 / 44 (`lib/theme/ink_tokens.dart`,
  `InkType`). Body text is 16. Line height is 1.45-1.5 for body text and
  1.1-1.25 for titles. Letter spacing is tightened only on display sizes,
  never by more than 0.02 em.
- Hierarchy comes from size and space, not from extra weights.
- Numbers always use Latin digits in Alexandria with tabular figures, in
  both languages.
- Both faces are bundled with their licences (`nutri_flow/assets/fonts/`,
  SIL OFL). The PDF also bundles Cairo as a fallback.

## Spacing

The app works on a 4-point scale (`InkSpace`): 4, 8, 12, 16, 20, 24, 32,
40, 48 and 64. The screen gutter is 20. Readable widths are 480 for forms,
720 for content and 1180 for wide layouts. Corner radii are 10 (inner), 18
(cards) and 28 (tiles and sheets). Touch targets are at least 48.

## Clear space and minimum size

- **Clear space = x, where x is a quarter of the mark's height** (12 units
  on the 48 grid; 10 px when the lockup is 40 px tall). Keep x free on
  every side of the mark or lockup. In the lockups, the gap between the
  mark and the names is exactly x.
- **Minimum size:** the mark is 16 px, but use it at 24 px or more where
  you can (it is tested at 24 px). The horizontal lockup is at least 24 px
  tall; below that, use the mark alone. The app tile is at least 29 pt
  (the smallest iOS settings icon).
- In the app, the lockup is 40 px tall on the sign-in, change password,
  subscription ended and setup screens, and 32 px at the top of every
  main screen's header and in the admin sidebar. Pushed screens have no
  room for the lockup beside the back button and actions at the smallest
  phone width with large text, so they show the mark alone at 24 px. Logos are pictures: they keep
  their size at any text scale, and screen readers hear "NutriFlow" (or
  "نيوتري فلو" in Arabic).

## Misuse

![Six ways not to use the mark](png/misuse.png)

Do not:

- stretch, squash, rotate, skew or mirror the mark;
- recolour it outside the table above, put the green dot on a light
  background, or use two-tone colour on a photo (use mono-reverse);
- outline it, or add a shadow, glow, gradient, bevel or blur behind it;
- set the names in another typeface, retype them, or change their order
  within a lockup (Arabic layouts use the `-rtl` lockup instead);
- put anything inside the clear space, or put the logo on a busy image
  without a plain backing;
- pair it with the old NutriFlow logo, which was retired in Step 5.

## Where the brand is applied

| Place | What | Source |
|---|---|---|
| Android launcher | adaptive icon: Forest background, white mark with the green dot, monochrome layer for themed icons; legacy PNGs | `nutri_flow/assets/icon/` via `flutter_launcher_icons` |
| iOS launcher | full-bleed Forest square tile, no alpha | same |
| macOS, Windows, web | rounded tile on the macOS grid; `.ico`; favicon and PWA icons | same |
| Launch screens | page colour per light/dark mode with the rounded tile in the centre; Android 12+ system splash with the mark on a Forest circle | `android/.../res/drawable*/launch_background.xml`, `values*-v31/styles.xml`, `ios/Runner/Base.lproj/LaunchScreen.storyboard` |
| First Flutter frame | the same tile while the session loads, so the launch screen hands over seamlessly | `lib/features/auth/session_gate.dart` |
| Sign-in, change password, subscription ended, setup | 40 px horizontal lockup (mark first in English, `-rtl` in Arabic) | `lib/widgets/brand.dart` |
| Main screens (home, patients, plans, food bank; the admin overview, dietitians, packages and shared foods on phones) | 32 px horizontal lockup at the top of the header, at the start edge, above the title (`-rtl` in Arabic; light or dark variant with the theme) | `InkRootPage` in `lib/widgets/page.dart` |
| Admin sidebar | small lockup (32 px); the pages beside it do not repeat it (`BrandScope`) | `lib/features/admin/admin_shell.dart` |
| Pushed screens (settings, calculator, library, PDF preview, plan builder, dietitian detail) | the mark alone, 24 px, beside the back button (light or dark variant with the theme); never right before a title in the bar, where the mark (the letter nun) would read as part of the first word | `InkTopBar` in `lib/widgets/page.dart`, `BrandMark` in `lib/widgets/brand.dart` |
| Patient profile | the mono-reverse (white) mark, 24 px, beside the back button on the Forest header band while the header is open; it fades out before the patient's name shows in the collapsed bar | `lib/features/patients/patient_profile_screen.dart` |
| PDF cover, no clinic logo | the brand layout (Fresh Ink): white mark with the green dot straight on the Forest header band; the other layouts: the mark in the clinic badge in the plan theme's main colour | `NutriFlow-backend/app/templates/brand_mark.html` |
| Display name | "NutriFlow" on Android, iOS, macOS, web, Linux and Windows | platform configs |

## Rebuilding and switching concept

```sh
# any virtualenv; nothing is installed system-wide
pip install fonttools uharfbuzz cairosvg pillow
cd <repo root>
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib python brand/tools/build_brand.py --chosen nun
cd nutri_flow && dart run flutter_launcher_icons
```

`--chosen wave` or `--chosen closing-ring` switches the concept. The script
then rewrites `logo/`, `icon/`, `png/`, `concepts/` and every place the
app and the PDF draw from (`lib/theme/brand_art.dart`,
`assets/icon/*.png`, the launch images and `brand_mark.html`) and the
platform colours (Android `colors.xml` / `splash_colors.xml`, the iOS
`LaunchBackground` colour and storyboard, the `flutter_launcher_icons`
colours in `pubspec.yaml`, `web/manifest.json`). After switching, run
`flutter test test/theme/brand_test.dart` and the backend
`tests/test_pdf_palette.py`.

To change a colour: edit `nutri_flow/tool/palette_seeds.json`, then

```sh
cd nutri_flow
python3 tool/gen_ink_palettes.py > lib/theme/ink_palettes.dart
python3 tool/gen_ink_palettes.py --python > ../NutriFlow-backend/app/pdf_palettes.py
cd .. && DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib python brand/tools/build_brand.py --chosen nun
cd nutri_flow && dart run flutter_launcher_icons
```
