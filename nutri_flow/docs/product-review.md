# NutriFlow — product review

Date: 2026-11-11. Scope: the Flutter app (`nutri_flow/`), `supabase/schema.sql`, `NutriFlow-backend/` (PDF service), README and spec. Paths are relative to the repo root (`NutriFlow/`).

Method: three parallel reviews (flows and taps, UX/UI, product gaps) and a fourth pass that checked every claim against the code. Refuted or overstated findings were dropped or re-ranked. The requested skills `vectorlab-ux-skills:ux-audit` and `design:design-critique` are not installed ("Unknown skill"). The UX pass used Nielsen's heuristics and a visual-consistency critique instead. No code was changed.

Ranking is by impact on a sale to a paying dietitian:
- **Blocker**: stops a purchase or causes churn in week one.
- **Important**: noticeably weakens the product against a competitor or a spreadsheet.
- **Nice-to-have**: polish.

---

## Bottom line

Today NutriFlow is a PDF formatter for one dietitian who owns a Supabase project and a Render deployment. It can't be sold for three reasons:

1. **It can't be installed by a customer.** There are no accounts. The buyer has to host three services, and the first screen is a developer error.
2. **It isn't safe to hand to a second customer.** Every table is world-readable and world-writable, and all data sits in one pool.
3. **It doesn't model the job.** There is no patient and no visit. The calculator throws its result away. A 7-day plan costs about 150–185 taps because nothing can be reused.

The parts worth keeping are the calculator maths, the content banks and the PDF layouts. They need to be reorganised around **patient → visit → plan**.

---

## 0. Fix now (not a sale issue, a live risk)

- **The live Supabase key is public.** It sits in `nutri_flow/README.md:31` and is pushed to `github.com/AHNXD/NutriFlow`, in history since `61f0baa` and also in `a60f0bf` and `821dd22`. Every table has `allow_all_v1 … using (true) with check (true)` (`supabase/schema.sql:233-238`), so that key gives anyone full read, write and delete on all plans and both storage buckets.
- **The PDF endpoint is open.** `POST /generate-plan-pdf` has no auth, uses CORS `*` and runs with the service-role key (`NutriFlow-backend/app/main.py`, `routers/plan_pdf.py`, `config.py:17`). It returns any plan's PDF for any `plan_id`.
- **What to do:** if the database holds real patient names, rotate the key, remove it from the README and its history, and add auth to the PDF endpoint.

---

## 1. Weaknesses (things that exist but hurt the sale)

### Blocker

**W1. No data isolation between customers.**
- **Where:** `supabase/schema.sql` (RLS block, storage policies), `nutri_flow/lib/config/env.dart`, `NutriFlow-backend/app/plan_repository.py:87-92`.
- **What happens:** RLS is `using (true)` on all 14 tables, and the anon key is compiled into every build. No table has an owner or clinic column. The banks are explicitly global. The PDF service brands every plan with the first `dietitian_profile` row (`limit 1`), so on a shared backend every customer's PDFs would carry one clinic's logo.
- **Why it matters:** you can't put a second customer on this.

**W2. Setup is for developers only, and the buyer must self-host.**
- **Where:** `nutri_flow/lib/main.dart`, `lib/screens/home/setup_required_screen.dart`, `lib/screens/plan_builder/plan_detail_screen.dart:189`, `NutriFlow-backend/Dockerfile`.
- **What happens:** without compile-time `--dart-define` values, the app shows a text-only screen telling the user to `شغّلي التطبيق مع متغيرات SUPABASE_URL…`, with no buttons. Exporting without a configured service shows `PDF_SERVICE_URL — راجعي README`.
- **What a buyer would have to do:**
  1. create a Supabase project
  2. paste `schema.sql`
  3. deploy a WeasyPrint Docker image with the service-role key
  4. set up an n8n keep-alive
  5. build the app themselves

  No dietitian can do this.

**W3. The calculator is a dead end.**
- **Where:** `nutri_flow/lib/screens/calculator/calculator_screen.dart:13-15`.
- **What happens:** the class doc says it *"reads nothing and writes nothing."* All inputs live in widget state and are lost when you go back or switch rail sections (`app_shell.dart:167` rebuilds the destination, with no `IndexedStack`). There is no save, copy, or "create plan from this". `plans` has no kcal, macro or exchange columns.
- **Why it matters:** the plan can never be checked against the number the calculator produced, and the product's core promise breaks there.

**W4. Building a plan costs about 150–185 taps.**
- **Where:** `lib/screens/plan_builder/day_builder_view.dart`, `meal_editor_sheet.dart`, `lib/services/plan_service.dart`.
- **What happens:** 7 days × 5 fixed slots means 35 separate sheet openings (add → pick → save). There are also 7 motivational-message dialogs. Drinks, supplements and allowed/forbidden items are re-picked on every plan.
- **What's missing:** duplicate plan, copy day, repeat meal and templates (see M5).
- **Why it matters:** a dietitian with a patient in the chair won't accept this.

**W5. The patient-facing PDF is branded NutriFlow and contains draft text.**
- **Where:** `NutriFlow-backend/app/templates/layouts/*/cover.html`, `day.html`, `notes.html`, `templates/base.html:5`, `plan_detail_screen.dart` (`_exportPdf`).
- **NutriFlow branding:** all 5 layouts print `NUTRIFLOW` on every page. The PDF title is `— NutriFlow`, the share text is `خطة غذائية — NutriFlow`, and the file is `nutriflow-plan-<uuid>.pdf`.
- **Draft text sent to the patient:** empty days print `لم تُضَف وجبات لهذا اليوم بعد.`. The aurora and bloom covers print `0 مكمّل`.
- **Wrong Arabic:** `{{duration_days}} أيام` gives `1 أيام` and `14 أيام`. The no-logo badge is `(name or 'NF')[:2]`, so `د. لينا` becomes `د.`.
- **Why it matters:** the PDF is the deliverable the dietitian's own patient sees. If another brand is on every page, the clinic won't pay.

### Important

**W6. The plan header is locked after creation.**
- **Where:** `create_plan_screen.dart`, `plan_detail_screen.dart`, `plan_service.dart`, `lib/providers/plan_providers.dart`.
- **What happens:** patient name, dietitian name, days, fasting and notes have no update path, and days can't be added or removed.
- **Why it matters:** a typo in the name on the PDF cover, or extending a plan from 7 to 14 days, means deleting the plan and rebuilding every meal.

**W7. Editing or deleting a bank item silently rewrites plans already sent.**
- **Where:** `supabase/schema.sql:179-221`, `NutriFlow-backend/app/pdf_renderer.py:62-92`, the bank delete actions.
- **What happens:**
  - Plan meals store only `recipe_id`, so editing a recipe changes every past plan that uses it.
  - Deleting a recipe leaves meals named `—`.
  - `plan_drinks` and `plan_food_lists` cascade, so deleting a drink removes it from every plan.
  - Plan supplements become nameless dose rows.
  - The delete confirm only says `حذف "X"؟`. It doesn't say the item is used in N plans.
- **Why it matters:** there is no record of what a patient was actually given.

**W8. Saves fail silently, typed meals are lost, and users see raw errors.**
- **Where:** `meal_editor_sheet.dart:132`, `day_builder_view.dart:224,280`, `plan_sections.dart:94-96`, all bank screens, `lib/widgets/async_value_view.dart`, `lib/services/pdf_export_service.dart:27`.
- **What happens:** the meal sheet closes before `saveMeal` runs, with no try/catch, so on a bad connection the meal is gone and the PDF goes out without it. Bank create, update and delete have no error handling. Errors show raw `$e` text or the server's response body.

**W9. The meal editor has broken paths.**
- **Where:** `meal_editor_sheet.dart:115-116,129,347`, `supabase/schema.sql:182`.
- **What happens:**
  - Manual meal type offers `مشروب`, but `plan_meals` has a check constraint without `drink`. The save fails after the sheet has closed, unhandled.
  - The "save to bank?" modal fires on every manual save, including edits. Accepting again creates a duplicate recipe each time.
  - An empty submit returns silently, with no message.

**W10. Plan checkboxes race, and writes are not atomic.**
- **Where:** `plan_sections.dart:87-96`, `plan_service.dart:23-35,153-158`.
- **What happens:**
  - `setPlanDrinks` deletes everything and then inserts. A failure between the two calls wipes the plan's drinks.
  - Quick double taps can violate the primary key and throw.
  - `createPlan` inserts the plan and its days in separate calls, so it can leave a plan with zero days and no way to add them.

**W11. Export goes out unseen.**
- **Where:** `plan_detail_screen.dart:160-182,236-241`, `pdf_export_service.dart:20`, `NutriFlow-backend/README.md`.
- **What happens:** there is no preview, so the patient sees the PDF before the dietitian does. `http.post` has no timeout. The free Render tier cold-starts in 30–60 s, and the only feedback is a 20 px spinner in place of the app-bar icon.
- **Why it matters:** the first export of the day looks broken.

**W12. The exchange bank is orphaned.**
- **Where:** `lib/screens/exchange_bank/`, `lib/providers/exchange_food_providers.dart`.
- **What happens:** nothing else in the app, calculator or backend reads it. The README lists exchange plans and the exchange PDF as not done, yet the home screen presents it as a main bank.

**W13. There are four overlapping food stores with no links.**
- **Where:** `recipe_bank/`, `drinks_bank/`, `exchange_bank/`, `food_lists/`, `lib/models/meal_type.dart`.
- **What happens:**
  - Recipes allow type `drink` while a separate helper-drinks bank has the same fields.
  - Allowed/forbidden items are free text, not linked to foods.
  - The meal picker ignores the slot, so drink recipes show under breakfast.

**W14. Every plan starts on the same hard-coded PDF style, and some data is entered twice.**
- **Where:** `create_plan_screen.dart:105-110,151-156`, `plan_detail_screen.dart` (`_pickPdfStyle`), `settings_screen.dart`.
- **What happens:**
  - There is no clinic default: every plan starts on the hard-coded `emerald`/`aurora`.
  - Layout and palette are picked on the create form, before any content exists, and again in a dialog.
  - The dietitian name is a required plan field that duplicates the profile name.

**W15. The day structure is fixed.**
- **Where:** `lib/models/meal_type.dart:23-29`, `meal_editor_sheet.dart:147`.
- **What happens:**
  - Every day has 5 fixed slots (salad is its own slot).
  - `sort_order` is always 0 and there is no reorder.
  - Meals have no times, and there are no pre/post-workout slots and no second snack.
- **Why it matters:** intermittent-fasting plans, which the `fasting_hours` field implies, have no eating window.

**W16. The calculator has no clinical guard-rails.**
- **Where:** `calculator_screen.dart:115-120,252-266`, `lib/models/nutrition_math.dart:139-172`.
- **What happens:** nothing warns when the target falls below BMR or under 1200/1500 kcal. Protein can only be set as a percentage, with no g/kg mode, and there are no pregnancy or condition adjustments. A small older woman on `loseFast` gets about 1000 kcal with no flag.

**W17. The calculator is unusable on a phone.**
- **Where:** `calculator_screen.dart`, `lib/widgets/layout.dart:185`, `lib/widgets/app_shell.dart`, `lib/screens/home/home_screen.dart`.
- **What happens:** results only sit beside the inputs at 1024 px and up. On a phone they are below six input cards. The calculator itself is under the fold on the phone home screen, alone in a "tools" group after six banks.

**W18. No form warns about unsaved changes.**
- **Where:** all forms. There are 0 `PopScope` in `lib/`.
- **What happens:** back, swipe or ✕ discards a half-built recipe, a meal sheet or a new plan.
- **Inconsistent saving inside a plan:** drinks and lists auto-save, but the custom closing message only saves on `حفظ`, so switching tabs loses it.

**W19. Phone layout breaks.**
- **Where:** `lib/widgets/ingredient_list_editor.dart:113-132`, `plan_sections.dart:526`, `tips_bank_screen.dart:149`, `food_lists_screen.dart:187`, `day_builder_view.dart:134`, `plan_detail_screen.dart`.
- **What happens:**
  - **Ingredient rows:** about 30 px of usable text width for quantity and unit at 360 px.
  - **Dialogs:** four AlertDialogs have no scroll view and overflow when the keyboard opens.
  - **Plan screen:** about 176 px of stacked app-bar and tab chrome.

**W20. Arabic-Indic digits are rejected.**
- **Where:** `calculator_screen.dart:351,637,739,883,926`, `exchange_bank_screen.dart:234,339`, `create_plan_screen.dart`.
- **What happens:** the `[0-9.]` filters silently drop `٠-٩` and `٫`, so on Arabic-numeral devices the fields look dead. The UI itself mixes `١٥غ` and `15 غ`.

**W21. Every action needs two remote services awake.**
- **Where:** `lib/services/*.dart`, `pubspec.yaml`, `plan_providers.dart:90-107`.
- **What happens:** there is no local cache. Opening a 31-day plan is about 35 sequential round trips. The Supabase free project pauses, and Render cold-starts.
- **Why it matters:** bad clinic Wi-Fi means no plan while the patient waits.

**W22. Navigation fights the desktop layout.**
- **Where:** `plans_list_screen.dart:58,81,86`, `app_shell.dart`.
- **What happens:** the rail promises "no push, no back button", but the plan and form screens push full-screen and cover it. Switching sections loses state.

### Nice-to-have

**W23. Bank editing is inconsistent.**
- **Where:** all bank screens, `plan_sections.dart:38-50`, `food_lists_screen.dart:120-126`.
- **What happens:**
  - **Four different edit patterns:** a full-screen form, a dialog, a pencil icon, or no edit at all.
  - **Uneditable items:** plan supplements and food-list items can't be edited (`updateSupplement` exists but has no caller).
  - **Search:** only the recipe bank has it.

**W24. Empty states lead nowhere.**
- **Where:** all banks, `recipe_bank_screen.dart:76-82`, `plan_sections.dart:68`.
- **What happens:** only the plans list's empty state has a button. A search with no results says `لا توجد أكلات بعد`, as if the bank were empty. Empty plan tabs tell the user to go back to the home screen. The closing tab shows tips that are still loading as `البنك فارغ`.

**W25. The meal picker shows the whole bank.**
- **Where:** `meal_editor_sheet.dart:264-270`.
- **What happens:** it doesn't filter by slot, has no thumbnails or kcal, and searches by name only.

**W26. Search ignores Arabic spelling variants.**
- **Where:** `lib/providers/recipe_providers.dart`, `meal_editor_sheet.dart:268`.
- **What happens:** there is no normalisation of أ/إ/آ, ة/ه or ى/ي, so `سلطه` doesn't find `سلطة`.

**W27. RTL errors.**
- **Where:** `home_screen.dart:276`, `plans_list_screen.dart:119`, `ingredient_list_editor.dart:211`, `steps_list_editor.dart:73`, `recipe_bank_screen.dart:164`, `plan_sections.dart:170`, `lib/widgets/calc_steps_panel.dart:130`.
- **What happens:**
  - The main Plans card uses `chevron_left`, which points right in RTL, so it reads as "back".
  - Padding uses LTR-only `fromLTRB` and `only(left:)`, and positioning uses `Positioned(left:)`.
  - Calc steps force LTR around Arabic units, which breaks the bidi order, and ask for a `monospace` font that isn't bundled.

**W28. The tips bank is confusing.**
- **Where:** `tips_bank_screen.dart:88`.
- **What happens:** it mixes the closing-message source with the per-day headings. Tip categories do nothing. Recipes also have a separate `tip` field, and the dietitian can't tell where any of this text lands without exporting.

**W29. The design system is defined but not used.**
- **Where:** `lib/theme/app_theme.dart` against all screens.
- **What happens:**
  - `AppSpacing` is used once.
  - There are about 20 gap values and 10 corner radii.
  - Raw `Colors.black38/54` and `redAccent` replace the theme tokens.
  - Page gutters are 12 px in the banks and 32 px in plans.
  - The default PDF palette, emerald, is off-brand.

**W30. Accessibility gaps.**
- **What happens:**
  - About 17 icon buttons have no tooltip.
  - There are no semantics labels.
  - White text sits on the aqua end of the header gradient, at about 2:1 contrast.
  - `black38` placeholders are about 2.7:1, which fails AA.

**W31. Copy problems.**
- **Where:** `setup_required_screen.dart`, `plan_detail_screen.dart:130,189`, `plan_sections.dart:409`, `app_shell.dart`, `food_lists_screen.dart:21`, `settings_screen.dart:84`.
- **Gender:** some messages address the user as feminine (`راجعي`), others as masculine (`أضف`).
- **Naming drift:** labels don't match their screens. The gear says الإعدادات but opens الملف الشخصي, and المسموح والممنوع opens a screen titled الأطعمة المسموحة / الممنوعة.

**W32. Dead code and stale previews.**
- **Where:** `lib/widgets/closing_message_picker.dart` (unused, duplicates `PlanClosingView`), `test/previews/*.png`.
- **What happens:** the previews only show Home and predate the exchange bank.

---

## 2. Missing features

### Blocker

**M1. Accounts, sign-in and per-clinic data.**
- Supabase Auth, `clinic_id`/`owner_id` on every table and RLS keyed to it.
- The PDF service checks the caller's JWT and resolves the profile by the plan's clinic.
- Fixes W1 and is a prerequisite for M7.

**M2. A hosted backend and first-run onboarding.**
- You operate one backend. The buyer signs up in the app; they never see Supabase or Render.
- A wizard covers clinic name, logo, contact, PDF defaults and starter content.
- Replaces `setup_required_screen.dart`.

**M3. Patient records.**
- There is no patients table: a patient is `plans.patient_name text` (`supabase/schema.sql:133`).
- **Needed:** demographics, phone, diagnosis, medications, labs, allergies, dislikes and goal.
- **Search:** by name or phone. Today the plans list (`plans_list_screen.dart`) is the only patient index, with no search, sort or status.

**M4. Follow-up visits and progress tracking.**
- Each visit stores date, weight, waist, body fat and notes, and the next appointment.
- A trend chart shows progress over visits.
- Each visit links to the plan issued at it.
- Most of a dietitian's day is follow-ups. The spec deferred this (`nutrition-planner-spec.md` §8), and it is the first thing she reaches for at week 2.

**M5. Plan reuse.**
- Duplicate a plan (for the same or another patient), save it as a template, and start a new plan from a template.
- Copy a day to other days, and repeat a meal across days.
- Auto-rotate motivational messages.
- This is the fix for W4.

**M6. Calculator → visit → plan handoff.**
- The calculator runs inside a visit, prefilled from the last measurements.
- Its result is saved, and the target kcal, macros and exchanges carry into the plan.
- The day builder shows target against the running total.
- This is the fix for W3.

**M7. Licensing and payment.**
- A trial, subscription status, server-enforced limits and a paywall screen.
- IAP on mobile, or Stripe/Paddle for desktop.
- Today nothing in `pubspec.yaml` or `lib/` handles any of this.

### Important

**M8. Full PDF branding.**
- The profile (`lib/models/dietitian_profile.dart`, `settings_screen.dart`) holds only name and logo. Add phone or WhatsApp, address, social handles, licence number, a brand colour, and clinic-default layout and palette.
- At most a small "made with NutriFlow" footer, if any.

**M9. PDF clinical content.**
- Add issue date, next-visit date, an optional targets block and a configurable medical disclaimer.
- The PDF lists supplement doses with no "consult your physician" line, and the templates have no date at all.

**M10. Sent-document history.**
- Archive each exported PDF against the visit, and snapshot bank content into the plan when it is attached.
- This fixes W7 and answers "what did I give her last time?"

**M11. Direct WhatsApp send.**
- `url_launcher` is already a dependency and unused.
- With a patient phone number (M3), add "send on WhatsApp" with a templated message.
- Name the file `<patient> — <date>.pdf`.

**M12. Preview screen before sending.**
- Share, WhatsApp, Save and Print, plus a real progress state and a timeout with retry. This fixes W11.

**M13. Backup, export and import.**
- Export everything as JSON or CSV, import recipes and food lists from CSV, and run nightly backups on the hosted backend.
- Every bank starts empty and is filled one form at a time. Someone moving from Excel or Gamma has to retype hundreds of recipes.

**M14. Starter content.**
- Seed Arabic recipes, tips, allowed/forbidden lists and exchange foods for every new account.
- Shared and read-only; each clinic copies what it wants.

**M15. Nutrition data on foods.**
- Recipes and ingredients carry no kcal or macros (`lib/models/recipe.dart`, `ingredient.dart`).
- Without them, M6's target-vs-total check is impossible. This is a large data job; decide scope first (Q3).

**M16. Exchange-based plans, or hide the exchange bank.**
- The bank exists, but the plan builder, calculator and PDF don't use it. Finish exchange plans or remove the entry until they exist.

**M17. Privacy and consent.**
- Accept terms and privacy at sign-up, capture consent per patient, and offer full deletion and export of a patient's data.
- Add audit fields, a data region suited to the market, and private storage buckets.
- Required once M3 exists, and app stores review health apps for it.

### Nice-to-have

**M18. A "due for follow-up" list.**
- Built from next-visit dates, on the home screen.
- A full calendar is optional.

**M19. Session fee and paid tracking.**
- Simple invoicing, later.

**M20. Localisation.**
- Move strings to ARB and use gender-neutral copy.
- Add English only when you target beyond the first market. Today `Locale('ar')` is forced in `main.dart`.

**M21. An offline cache of banks and open plans.**
- Paid always-on hosting comes first, because it removes most of W21.

---

## 3. Proposed screen structure and navigation

Today there are 15 screens behind 8 flat destinations plus Settings. The phone home is a hub of six bank cards, and the core jobs (patient, calculator, plan) are not connected. The proposal has four top-level destinations, organised around the patient.

```
Sign in / Sign up ─► Onboarding wizard (new) ─► Today
                                                  │
Bottom bar (phone) / rail (desktop):              │
                                                  ▼
┌ Today (new, replaces HomeScreen hub)
│   Follow-ups due · recent patients · draft plans
│   Actions: [New patient]  [Quick calculation]
│
├ Patients (new)
│   Search by name / phone · filter by status
│   └ Patient profile (new)
│       ├ Overview: demographics, allergies, dislikes, goal, phone
│       ├ Visits: list + weight/measurement chart
│       │   └ Visit (new): measurements + embedded Calculator (prefilled, saved)
│       │        └ [Create plan from this visit]
│       ├ Plans (per patient; duplicate / save as template)
│       │   └ Plan editor (reworked PlanDetailScreen)
│       │       ├ Header strip: editable patient/days/fasting/notes · target vs day total
│       │       ├ Days: side list on desktop, day picker on phone; copy day, repeat meal
│       │       ├ Extras: drinks + supplements + allowed/forbidden on one tab
│       │       ├ Closing message
│       │       └ [Preview] ─► PDF preview (new): Share · WhatsApp · Save · Print
│       └ Documents: every PDF sent, with date (new)
│
├ Library (merges 6 banks)
│   Tabs: Recipes & drinks · Allowed/forbidden · Supplements · Texts · Templates (new)
│   (Exchange foods: hidden until M16, then a tab)
│   One list+editor pattern: tap to edit, delete in editor, search on every tab
│
└ Settings (expanded)
    Clinic profile (name, logo, contact, licence, disclaimer)
    PDF defaults (layout, palette, watermark)
    Account & subscription (new) · Data: export / import / backup (new)
```

### What merges

| Today | Becomes | Why |
|---|---|---|
| Recipe bank + helper-drinks bank (+ recipe type `drink`) | **Library → Recipes & drinks**, with a type field | Same fields, two places (W13) |
| Recipes, drinks, exchange, tips, supplements, food-lists screens (6 destinations) | **Library**, one destination with tabs | Six near-identical list+editor screens, four edit patterns (W23) |
| Tips bank tabs "نصائح" / "رسائل تحفيزية" | **Library → Texts**, labelled by where the text appears in the PDF (closing message / day heading) | Categories do nothing (W28) |
| Plan tabs Drinks + Supplements + Allowed/Forbidden | **Plan editor → Extras**, one tab | Cuts the 6-tab bar and stacked chrome on phones (W19) |
| CreatePlanScreen + plan header | **New-plan sheet** (blank / from template / duplicate last), then an editable header strip in the editor | Header becomes editable (W6); style pickers leave the create form (W14) |
| PDF style picker (create form) + style dialog (detail) + per-plan dietitian name | **Settings → PDF defaults**, with a per-plan override in Preview | Style chosen once, name comes from the profile (W14) |
| Calculator destination | **Visit** (saved) + **Quick calculation** from Today (unsaved) | The calculator result gets somewhere to go (W3) |

### What disappears

- `SetupRequiredScreen`: replaced by sign-in and onboarding.
- The HomeScreen card hub: replaced by Today.
- The Plans list as a top-level destination: plans live under patients. An "all plans" filter can stay inside Patients.
- The standalone Calculator destination.
- The DrinksBank / DrinkForm pair.
- `ClosingMessagePicker` (dead code).
- The share-straight-from-the-app-bar export icon: replaced by Preview.

### What is new

- Sign in / Sign up
- Onboarding wizard
- Today
- Patients list
- Patient profile
- Visit
- PDF preview
- Documents history
- Library → Templates
- Settings → Account & subscription
- Settings → Data
- Paywall

### Target cost of the core jobs

| Job | Today | After |
|---|---|---|
| Add a recipe (4 ingredients, 3 steps) | ~28 taps | ~28 (unchanged; CSV import and starter content remove most of these) |
| Calculate calories | 6–8 taps, then the result is lost | Same taps, saved on the visit and carried into the plan |
| 7-day plan, new patient | ~150–185 taps | Template + 1-day edits + copy day: ~25–40 |
| 7-day plan, follow-up patient | Same as new (no duplicate) | Duplicate last plan + edits: ~10–20 |
| Export and send | 4 taps, unseen, UUID file name | Preview + WhatsApp to the stored number: 3 taps, seen first |

---

## 4. Open questions

Answers to Q1–Q4 change the ranking above.

1. **Who is the first buyer?** A solo private-practice dietitian on a phone, or a clinic on a laptop with several staff?
   - **Solo on a phone:** a per-user owner and phone-first layouts.
   - **Clinic with staff:** `clinic_id`, roles and a desktop-first plan editor.
2. **Will you run one hosted backend and charge a subscription, or sell a self-hosted licence?** The current architecture only fits self-hosting, and a dietitian can't do it. This review assumes hosted.
3. **Does the calculator drive the plan?** Should a plan have a kcal and exchange target that meals are checked against? If yes, recipes need nutrition data (M15), which is a big content job. If no, the calculator is a reference tool and M6 shrinks to "save the result on the visit".
4. **Are exchange-based plans in scope for the first sale?** If not, should the exchange bank be hidden now?
5. **Branding on the PDF.** Is the PDF fully white-label (clinic only), or is a small "made with NutriFlow" footer acceptable as marketing?
6. **Clinical numbers on the patient's PDF.** Should the patient see target kcal, macros and exchanges, or are those for the dietitian only?
7. **First market and its rules.** Which market comes first (KSA, UAE, Egypt, Jordan, other)? That sets the hosting region, consent and retention rules, and whether Arabic-Indic digit input (W20) is a blocker.
8. **Pricing model.** Per seat per month, tiers by active patients, or a one-time licence? Trial length? Is there a free tier?
9. **Starter content.** Who writes and maintains the Arabic recipe, tip, food-list and exchange banks shipped to new accounts?
10. **Helper drinks.** Is a "helper drink" meaningfully different from a drink recipe for the dietitian? If not, merge them, as proposed.
11. **Follow-up practice.** Do dietitians usually adjust last visit's plan, or rebuild it? This decides whether "duplicate last plan" or templates comes first.
12. **Delivery channel.** Is WhatsApp the main channel? Is a PDF file enough, or will patients expect a link or a patient app later?
13. **Copy register.** Should the copy address the user neutrally, or let each dietitian choose a gendered form?
14. **Real data.** Does the current Supabase project hold real patient data? That decides how urgent section 0 is.
15. **PDF hosting.** Will you keep the free Render tier? A 30–60 s cold start on the first export of the day reads as "broken" in a demo.
