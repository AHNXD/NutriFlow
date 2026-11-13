# UI v2 inventory — what the old screens do

Written before building `lib/ui_v2/`. One section per old screen: the
data it reads, the actions it offers, the validation it enforces. v2 must
cover every line here, or list it under "Gaps".

The app is Arabic-only (`locale: ar`, RTL), has no sign-in, and talks to
Supabase directly through the providers in `lib/providers/`. The PDF is
rendered by the FastAPI service in `NutriFlow-backend/` from a plan id.

## Data facts that shape the redesign

- **No patient entity.** A plan stores `patientName` as text. "Patients"
  in v2 are derived by grouping plans by normalised name.
- **No nutrition values on meals.** `PlanMeal` points at a `Recipe` or
  carries a custom name, ingredients (`item`, `amount`, `unit` strings)
  and steps. Nothing on a plan or meal holds kcal or macros, and a plan
  has no calorie target.
- **The food bank is an exchange bank.** `ExchangeFood` has a household
  measure, optional grams, and a list of exchange allocations
  (group × count). Macros come from `ExchangeFood.macros()`; there is no
  per-100 g data.
- **No measurements, goals, contacts or auth.** The dietitian profile is
  a name and a logo URL.

## Shell (`widgets/app_shell.dart`)

- Four destinations: Plans, Calculator, Banks, Settings.
- Each destination keeps its own navigator alive; re-selecting the
  current destination pops to its root. Bottom bar hidden on pushed pages.
- `main.dart`: shows `SetupRequiredScreen` when Supabase is not
  configured; light/dark follows the system; reduced motion disables
  splash ripples.

## Plans list (`plan_builder/plans_list_screen.dart`)

- Reads `planListProvider` (all plans, newest first).
- Search by patient name (Arabic-folded match), pull to refresh.
- Row: initial avatar, patient name, "N days · fasting H h · date".
- Actions: open plan, delete plan (confirm; cascades days/meals/
  supplements), new plan → create form → opens the new plan.
- States: empty (create first plan), no search results (clear search),
  error (retry), loading.

## Create plan (`plan_builder/create_plan_screen.dart`)

- Fields: patient name (required), dietitian name (required, prefilled
  once from the profile), days (required, 1–31, default 7), fasting hours
  (optional, 1–24), fasting notes, general notes.
- `planListProvider.create` inserts the plan and seeds one `plan_days`
  row per day.

## Plan detail (`plan_builder/plan_detail_screen.dart`)

- Reads `planDetailProvider(planId)`: plan, days with meals, drink ids,
  supplements, food-list ids.
- Header: patient name, "N days · fasting · created date".
- Actions: preview PDF (primary), delete plan (confirm, then pop).
- Tabs: Days, Drinks, Supplements, Food lists, Closing message.
- States: skeleton, error with retry.

## Days tab (`plan_builder/plan_days_tab.dart`)

- Day switcher (prev / next / pick from a sheet); day progress = how many
  of the five slots (breakfast, lunch, dinner, salad, snack) have a meal.
- Day message: type one or pick from motivational messages; saved with
  `setDayMotivationalText`.
- Slots: each lists its meals (recipe name, or custom name; "adjusted
  quantities" marker when `customIngredients` is set; "deleted from bank"
  when the recipe is gone). Empty slot → add.
- Meal actions: edit, add another to the slot, delete with undo
  (re-adds as a new meal).

## Meal editor (`plan_builder/meal_editor_page.dart`)

- Mode: from bank / by hand.
- From bank: searchable recipe choice (recipes of the slot's type first),
  optional "adjust quantities for this patient" → editable ingredient and
  step lists saved as `customIngredients` / `customSteps`.
- By hand: name (required), slot, ingredients (with optional one-level
  sub-recipe), steps, optional photo (uploaded to the recipe image
  bucket), optional "also save a copy to the recipe bank".
- Saves through `planDetailProvider.saveMeal` (create when id starts with
  `new-`).

## Plan extras (`plan_builder/plan_extras_tabs.dart`)

- Drinks: checklist of `helperDrinkListProvider`; `setDrinks`.
- Supplements: list of this plan's supplements (bank name, dose, timing,
  notes); add / edit sheet (pick from bank, dose, timing, notes, defaults
  from the bank entry); remove with undo.
- Food lists: allowed / forbidden toggle, checklist grouped by category,
  select all / none; `setFoodLists` scoped to one type. Nothing chosen →
  that PDF page is omitted.
- Closing message: default line, a tip from the bank, or custom text
  (autosaves while typing); `updateClosingMessage`.

## PDF preview (`plan_builder/pdf_preview_screen.dart`)

- `pdfPreviewProvider(planId)` calls the PDF service and rasterises pages.
- Shows pages; Share writes the file to temp and opens the share sheet.
- Style: layout (5 designs), palette (8 colours), logo watermark on/off;
  each change saves and regenerates, keeping old pages visible.
- States: preparing (may take up to a minute), updating, service not
  configured, error with retry.

## Calculator (`calculator/calculator_screen.dart`)

- Method: American (Mifflin / IOM EER) or British (Henry).
- Sex, age, height, weight; adult activity (5 levels) or child activity
  (4 levels, American path for 3–18).
- Target kcal: follows maintenance until typed; goal presets
  (−500 … +500); shows deficit/surplus and estimated weekly change.
- Macro split %: protein / carb / fat, must total 100 (blocks results
  otherwise).
- Exchanges: anchors for milk, vegetable, fruit; milk fat and meat fat
  levels; carb-portion grams override (presets) — solves starch, meat,
  fat with `ExchangeSolver.solve`; shows achieved vs target and groups
  that overshot.
- Results: target kcal, BMI and band (not for children), maintenance,
  BMR, method, activity factor; macro grams; comparison of both methods;
  daily exchanges; step-by-step working for energy, macros, exchanges.
- Empty: "enter age, height and weight".

## Banks hub (`banks/banks_screen.dart`)

- Links to: recipes, exchange bank, drinks, supplements, tips,
  motivational messages, allowed/forbidden lists.

## Recipe bank + form (`recipe_bank/`)

- List with search (name or tag) and meal-type filter; image thumbnail.
- Edit / delete (confirm).
- Form: name (required), meal type (required), image (pick, upload after
  save), ingredients (with sub-recipes), steps, tip, tags (comma
  separated).

## Exchange bank + form (`exchange_bank/`)

- List with search; row shows name, household measure and exchange
  summary. Edit / delete.
- Form: name (required), household measure, grams, notes, exchange counts
  for six groups (at least one non-zero, else error); shows the macros the
  counts add up to.

## Drinks bank + form (`drinks_bank/`)

- List with search. Form: name (required), timing, ingredients, steps.

## Supplements bank (`supplements_bank/`)

- List with search. Sheet: name (required), default dose, timing, notes.

## Tips + motivational messages (`tips_bank/`)

- Tips: list with search (text or category), sheet with text (required)
  and category (general, hunger, hydration, motivation).
- Messages: list with search, sheet with text (required).

## Allowed / forbidden lists (`food_lists/`)

- Toggle allowed / forbidden, items grouped by category, search.
- Sheet: item (required), category (required), type.

## Settings (`settings/settings_screen.dart`)

- Dietitian / clinic name; logo pick, upload, remove; save.

## Setup required (`home/setup_required_screen.dart`)

- Shown when the build has no Supabase config. Plain statement, who can
  fix it, developer details folded away.

## Gaps — what v2 could not carry over or build, and why

- **Patients** are derived from plans by folded name. Two different people
  with the same name merge into one profile.
- **Measurements, goals, contact details, sign-in**: no data or backend for
  them; the profile has no Measurements section and the PDF footer carries
  the dietitian's name only.
- **Calories/macros per meal and in the plan builder's bar**: meals and
  recipes hold no nutrition values. The bar tracks the day's five slots
  instead; there is no "over target" state to show.
- **Needs on the profile and the PDF ring** exist only for plans created
  through the calculator's "Use in a plan", read back from the notes text.
- **Food bank** shows kcal per household portion (exchange data), not per
  100 g.
- **Persistence** of the haptics switch and of "later" on onboarding: no
  local settings store; both reset on launch.
- The "orchid" (purple) PDF palette is not offered in v2.
