# Design review — UI redesign (branch `ui-redesign`)

- **Date:** 2026-11-12
- **Reviewer:** Claude (automated sweep + screenshot review), for the owner's sign-off
- **Base commit:** `41e6eef` (fixes in the commit that adds this file)
- **Build:** widget-test renders with the bundled Cairo face and fake in-memory services (never the live database). Not a release build on a device — see "Not covered".

## Matrix

| Axis | Covered |
|---|---|
| Screens | 24: plans, new plan, plan days / drinks / supplements / food lists / closing, PDF preview, calculator, banks index, recipes + form, exchange + form, drinks + form, supplements + sheet, allowed/forbidden, tips + sheet, messages, settings, setup-required |
| Theme | light, dark (system-driven) |
| Direction | RTL (Arabic, the only shipped locale) |
| Text | 200% text scale + bold text on every cell, on the smallest phone (360×640) |
| Checks per cell | layout overflow, tap target ≥ 48 px, every tap target labelled, text contrast (Flutter guidelines) |
| States / sizes | phone, small phone, tablet; empty, error, no-results, loading, validation — in the 162 screenshot tests (`test/screenshots/`) |

The sweep is `test/a11y/sweep_test.dart` (48 cells) and now fails the build on any overflow or guideline miss. Shots: `flutter test test/a11y --dart-define=SHOT_DIR=<dir>` writes `NN--<screen>--<theme>--rtl.png`.

## Findings

| # | Grade | Finding | Where | Resolution |
|---|---|---|---|---|
| 1 | BLOCKER | At large text, any page header with an action squeezed its title to one letter per line (plans list and every bank list) | `lib/ui/page.dart` `PageHeader` | On a phone with large text, actions move under the title |
| 2 | BLOCKER | The five plan tabs overlapped each other at large text | `plan_detail_screen.dart` `_PlanTabBar` | Tabs size to their labels and scroll when text is large |
| 3 | BLOCKER | Button labels were cut with "…" ("إضافة الوص…", "مشار…") | `lib/ui/buttons.dart` | Labels wrap; never truncated |
| 4 | BLOCKER | Recipe and drink forms overflowed by 236 px (ingredient actions row) | `lib/widgets/ingredient_list_editor.dart` | The row wraps |
| 5 | BLOCKER | The four-way tip category control broke words mid-letter ("الجو ع") | `lib/ui/fields.dart` `AppSegmented` | Falls back to wrapping pills when the widest label cannot fit |
| 6 | BLOCKER | "مشاركة الملف" broke mid-word in the PDF footer | `lib/ui/page.dart` `StickyFooter` | Footer buttons stack at full width when text is large |
| 7 | BLOCKER | Plan supplements intro squeezed beside its button | `plan_extras_tabs.dart` | Stacks when text is large |
| 8 | FIX | Metadata lines cut after two lines | `MetaLine` | No line limit |
| 9 | FIX | Initial avatar clipped its letter at large text | `InitialAvatar` | Grows with the text size |
| 10 | FIX | Filter pills hid options past the screen edge | `ChoiceChipRow` | Pills wrap onto more lines |
| 11 | FIX | Back arrow used a non-adaptive icon (i18n gate) | `PageHeader` | `Icons.adaptive.arrow_back` |
| 12 | FIX | Arabic thousands separator (٬) made a typed number invalid | `lib/ui/number_input.dart` | Dropped as grouping; isolate marks dropped too; tested |
| 13 | NOTE | Search and "مثال: …" placeholders truncate at 200% | text fields | Single-line hints, Material default; the label above each field carries the meaning |
| 14 | NOTE | Short paired fields (amount/unit, household measure/weight) stay side by side at 200% | forms | Readable, no overflow |
| 15 | NOTE | Strings live in `UiStrings` and the screens, not ARB/gen-l10n | app-wide | One locale ships (Arabic); move to ARB if a second language is planned |
| 16 | NOTE | Numbers show in Western digits | app-wide | Deliberate (Direction B: tabular figures); Arabic-Indic and Persian input is normalised |
| 17 | NOTE | Maths in the calculator's step panel is pinned left-to-right | `calc_steps_panel.dart` | Deliberate: an expression must not reverse |
| 18 | NOTE | No haptics | app-wide | No setting to turn them off; left silent on purpose |

Everything else passed: contrast (palette tests plus the guideline on every cell, both themes), tap targets, labelled targets, directional geometry (`tool/check_i18n_bans.sh`), raw values, widget composition, forms and adaptive gates.

## Not covered (needs the owner, on a device)

- A release build on a low-end Android phone and an iPad.
- TalkBack and VoiceOver walk-through of the plan builder and one bank: every control reachable, no trap in text fields.
- Reduced motion recorded on video (code path: `resolveMotion` gives zero durations, ripples off).
- The PDF preview pages at 200% text (the sweep shows the frame; the page images render in `pdf_preview_shots_test`).

## Verdict

**SIGNED OFF for the automated half.** All 7 blockers and 5 fixes resolved and verified against new shots; 0 open blockers. The on-device pass above is still open and should be done before a store release.
