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

- **light**: for light backgrounds (paper `#F4F6FB` or white).
- **dark**: for dark backgrounds (canvas `#0C101A` or darker).
- **mono**: one colour, ink `#0B1020`. Use it for faxes, stamps, one-colour
  print and embossing.
- **mono-reverse**: one colour, white. Use it on photos or on any
  saturated colour.

The wordmark is Alexandria SemiBold (600), turned into outlines, so the
files render the same everywhere without the font installed.

## Colour

The logo uses the app's palette and nothing else. The values come from
`nutri_flow/tool/gen_ink_palettes.py` (`SEEDS`). The same seeds generate
the app palette (`lib/theme/ink_palettes.dart`) and the PDF palette
(`NutriFlow-backend/app/pdf_palettes.py`).
`nutri_flow/test/theme/brand_test.dart` fails if the logo files and the
palette ever disagree.

| Role | Hex | Palette slot | Where it goes |
|---|---|---|---|
| Brand blue | `#2452E0` | `brand` (light `primary`) | the mark on light backgrounds; the app tile; primary actions in light mode |
| Mint | `#2FD8A0` | `accent` (dark `primary`) | the dot on dark backgrounds and on the blue tile; primary actions in dark mode |
| Ink | `#0B1020` | light `ink` | the wordmark on light; the mono logo |
| Paper ink | `#F7F9FC` | dark `ink` | the mark and the wordmark on dark |
| White | `#FFFFFF` | `onBrand` | the mark on the blue tile; mono-reverse |
| Paper | `#F4F6FB` | light `canvas` | light backgrounds and the light launch screen |
| Night | `#0C101A` | dark `canvas` | dark backgrounds and the dark launch screen |

Contrast (WCAG ratio) of the pairs the logo uses:

| Pair | Ratio |
|---|---|
| Brand blue on paper / on white | 5.78 / 6.25 |
| Paper ink on night | 18.02 |
| Mint on night | 10.37 |
| White on brand blue | 6.25 |
| Mint on brand blue | 3.41 |
| Ink on paper | 17.51 |

Rules:

- **No mint on light backgrounds.** Mint is only 1.7:1 on paper, so on
  light backgrounds the whole mark is brand blue. The app follows the same
  rule: its light-mode primary is blue and its dark-mode primary is mint.
- **No brand blue on dark backgrounds.** It is only 3.0:1 on night, which
  is too weak for a mark. Use the dark variant: paper ink with a mint dot.
- **Keep accent colour to about a tenth of a screen** (60-30-10). Brand
  blue goes on the primary action, the active item and the logo, never on
  large background fills. The exception is the brand tile and the brand
  PDF cover, which are deliberate brand moments.
- The macro colours (protein `#F0654A`, carbs `#F2B233`, fat `#E8508F`,
  fiber `#8DBF3A`) and danger `#D8432F` are data and status colours. They
  never appear in the logo.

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
- In the app, the lockup is 40 px tall on the sign-in, first-run and setup
  screens and 32 px in the admin sidebar. It is a picture: it keeps its
  size at any text scale, and screen readers hear "NutriFlow" (or
  "نيوتري فلو" in Arabic).

## Misuse

![Six ways not to use the mark](png/misuse.png)

Do not:

- stretch, squash, rotate, skew or mirror the mark;
- recolour it outside the table above, put the mint dot on a light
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
| Android launcher | adaptive icon: brand blue background, white mark with mint dot, monochrome layer for themed icons; legacy PNGs | `nutri_flow/assets/icon/` via `flutter_launcher_icons` |
| iOS launcher | full-bleed square tile, no alpha | same |
| macOS, Windows, web | rounded tile on the macOS grid; `.ico`; favicon and PWA icons | same |
| Launch screens | page colour per light/dark mode with the rounded tile in the centre; Android 12+ system splash with the mark on a blue circle | `android/.../res/drawable*/launch_background.xml`, `values*-v31/styles.xml`, `ios/Runner/Base.lproj/LaunchScreen.storyboard` |
| First Flutter frame | the same tile while the session loads, so the launch screen hands over seamlessly | `lib/features/auth/session_gate.dart` |
| Sign-in, change password, first-run, setup | horizontal lockup (mark first in English, `-rtl` in Arabic) | `lib/widgets/brand.dart` |
| Admin sidebar | small lockup | same |
| PDF cover, no clinic logo | the mark in the clinic badge: brand blue in the brand layout (Fresh Ink), the design's main colour in the other layouts | `NutriFlow-backend/app/templates/brand_mark.html` |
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
`assets/icon/*.png`, the launch images and `brand_mark.html`). After
switching, run `flutter test test/theme/brand_test.dart` and the backend
`tests/test_pdf_palette.py`.
