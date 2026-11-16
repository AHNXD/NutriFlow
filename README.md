# NutriFlow

Flutter + Supabase + FastAPI app that replaces a dietitian's manual
Gamma-based weekly meal-plan workflow with reusable banks (recipes, tips,
helper drinks, supplements, allowed/forbidden foods) and one-click PDF
export. Full product/technical spec: [`nutrition-planner-spec.md`](nutrition-planner-spec.md).

## Layout

```
NutriFlow/
├── nutri_flow/           # Flutter app (mobile + desktop) — see nutri_flow/README.md
├── NutriFlow-backend/     # FastAPI PDF service — see NutriFlow-backend/README.md
├── supabase/
│   └── schema.sql         # full Postgres schema + RLS + storage bucket, run once
└── nutrition-planner-spec.md
```

(These map to the spec's suggested `mobile_app/` / `pdf_service/` names —
kept the existing folder names from how the project was already scaffolded.)

## Quick start

1. **Database**: create a free Supabase project, run `supabase/schema.sql`
   in its SQL editor.
2. **App**: `cd nutri_flow && flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`
   — see `nutri_flow/README.md` for the full flag list.
3. **PDF service** (optional while developing the app itself):
   `cd NutriFlow-backend`, follow its README, then pass
   `--dart-define=PDF_SERVICE_URL=...` to the app.

## Status vs. the spec's roadmap (§10)

- [x] 1. Supabase schema (`supabase/schema.sql`)
- [x] 2. Flutter project + Supabase connection + بنك الأكلات (full CRUD + image upload/compress)
- [x] 3. بنك النصائح / الرسائل التحفيزية / المشروبات / المكملات / المسموح-الممنوع
- [x] 4. "إنشاء خطة" + "باني اليوم" (recipe-from-bank or manual entry per meal, plan-level drinks/supplements)
- [x] 5. FastAPI service skeleton + Jinja2 templates for all pages (cover, day, instructions, allowed/forbidden, supplements, drinks, closing) + WeasyPrint wiring, Cairo font bundled locally
- [x] 6. Templates cover every page type described in the spec
- [x] 7. "تصدير PDF" button wired from Flutter to the service
- [ ] 8. Deploy FastAPI to Render + n8n keep-alive workflow — infra step, needs real accounts/credentials
- [ ] 9. End-to-end test with the dietitian's real data

### Beyond the spec: نظام الحصص الغذائية

The spec's calculator stopped at macros in grams. Grams are not what a
patient eats, so the exchange (حصص) layer was added on top:

- [x] Energy equations under both conventions, switchable per patient
      (`lib/models/energy_equations.dart`). American = Mifflin-St Jeor for
      adults and IOM/DRI EER for ages 3–18; British = Henry (Oxford), the
      equations SACN adopted in 2011, at every age. American is the
      default — switching it would silently restate plans already written
      against Mifflin.
- [x] Paediatric support. Sex alone is not enough: Henry has six age bands
      per sex, and EER has separate child equations with a sex-specific
      activity coefficient and a growth allowance. EER returns *total*
      energy, so no activity factor is applied on top of it.
- [x] Exchange solve (`lib/models/exchange_math.dart`). The dietitian sets
      milk, vegetable and fruit; starch, then protein, then fat are solved
      from what those leave — in that order, because each step consumes
      what the earlier groups contribute. Rounding to half exchanges
      cannot hit a macro target exactly, so the achieved grams and the
      delta are reported rather than hidden.
- [x] بنك الحصص (`exchange_foods`) — foods priced in exchanges instead of
      recipes, e.g. two eggs = 2 protein exchanges. Allocations are a jsonb
      list because one food can span groups (pizza is starch + protein +
      fat).
- [x] Shown working. Every result can expose the arithmetic that produced
      it — collapsed by default, one tap per section or one app-bar action
      for the lot. The steps are emitted *by* the calculation
      (`lib/models/calc_step.dart`), never re-derived for display, and a
      test asserts the final step equals the number actually used: a
      displayed sum that disagreed with the plan would be worse than
      showing nothing.
- [x] Configurable portion unit. The starch portion defaults to the
      convention's value (15 g US, 10 g UK) and can be set to anything —
      some practices count in 30 g portions (30/60/90/120). Protein and
      fat scale with carbohydrate, because a 30 g portion is twice as much
      of the same list foods; scaling carbohydrate alone would invent a
      food. It applies to starch and the readout only: milk (12 g) and
      vegetable (5 g) are off the 15 g grid, and fruit is a count the
      dietitian typed, so rescaling it would restate their input without
      them restating it.
- [ ] Exchange-based plans: a `plan_kind` on `plans`, per-meal exchange
      allocation, and spreading a day's exchange totals across meals.
- [ ] Snack position inside a day. `plan_meals` already carries
      `sort_order`, but `day_builder_view.dart` renders a fixed
      breakfast→lunch→dinner→salad→snack order, so a snack cannot sit
      between breakfast and lunch yet.
- [ ] PDF rendering for exchange plans (needs `NutriFlow-backend` work).

Per-exchange values are the American exchange lists (ADA / Academy of
Nutrition and Dietetics) — the only published table that carries protein
and fat per exchange, not just carbohydrate. The UK's own system counts
grams of carbohydrate per portion (10 g against the US 15 g) and defines
no protein or fat, so there is no British exchange table to swap in.
The method therefore sets two things: the energy equation, and the
default starch portion unit. That unit scales the starch exchange
proportionally, which also makes the British path self-consistent — before
it did, the readout said "20 portions" while the solve still used 15 g
exchanges.

Known limitation: both methods share the app's existing activity ladder
(1.2–1.9). SACN's own PAL bands were not reproducible from the primary
source during implementation, so no SACN-specific ladder was invented —
the British selection changes the BMR equation, which is the substantive
difference, and the comparison card isolates it.

**Biggest remaining gap:** the PDF's visual design is a first pass, not a
pixel-match to the Gamma reference the spec mentions — that needs a design
iteration once there's real plan data to look at. There's also no dedicated
"Plan Preview" screen in the app yet (the day builder doubles as an editable
preview).

## Notes on choices made while implementing (not fully pinned down by the spec)

- **State management**: Riverpod, chosen for clean async/loading/error
  handling across many CRUD screens.
- **RLS**: enabled but permissive (`using (true)`) for v1, since the spec
  explicitly defers login to a later version — see the header comment in
  `supabase/schema.sql` for the tightening path once there's more than one
  trusted holder of the anon key.
- **PDF service ↔ Supabase**: direct REST calls over `httpx` rather than the
  `supabase-py` SDK, to keep the Render free-tier cold start light (spec §6
  allows either).
