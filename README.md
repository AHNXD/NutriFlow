# NutriFlow

Weekly meal plans, a nutrition calculator and branded PDF export for
dietitians. Arabic first (right to left), with English.

One repository, three parts:

| Folder | What it is | README |
|---|---|---|
| `nutri_flow/` | Flutter app: Android, iOS, macOS, Windows, web | [`nutri_flow/README.md`](nutri_flow/README.md) |
| `NutriFlow-backend/` | FastAPI service: plan PDFs (WeasyPrint), admin and account endpoints | [`NutriFlow-backend/README.md`](NutriFlow-backend/README.md) |
| `supabase/` | Postgres schema, row-level security, storage buckets: `schema.sql` plus `migrations/` | below |
| `brand/` | Logo, icons and brand guide (`brand/brand-guide.md`) | |
| `docs/` | Architecture, decisions, security audit, release notes | |

How the parts fit: the app signs in with Supabase Auth and reads and writes
its own rows directly in Supabase; row-level security decides what each
account can see. The backend does what the app must not do with its own
key: rendering PDFs, creating dietitian accounts and changing passwords
(it holds the service-role key). There are two roles: an **admin** creates
dietitians and activates their subscriptions; a **dietitian** has patients,
plans, foods and libraries of their own.

## Run it locally

You need Flutter 3.47 (stable), Python 3.12, and a Supabase project for
development (never a production one).

1. **Database.** In the dev project's SQL editor run `supabase/schema.sql`,
   then every file in `supabase/migrations/` in filename order. In the
   dashboard: turn off sign-ups, set the access-token expiry to 900 s,
   keep refresh-token rotation on.
2. **Backend.** `cd NutriFlow-backend`, follow its README: install,
   fill in `.env` (`SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`,
   `SUPABASE_ANON_KEY`), `uvicorn app.main:app --reload`.
3. **First admin.** From `NutriFlow-backend/`:
   `ADMIN_EMAIL=... ADMIN_PASSWORD=... ADMIN_NAME=... python -m app.cli create-admin`
   (details in the backend README).
4. **App.** `cd nutri_flow`, put `SUPABASE_URL`, `SUPABASE_ANON_KEY` and
   `PDF_SERVICE_URL` in `env/dev.json` (git-ignored) and run
   `flutter run --dart-define-from-file=env/dev.json`. Without them the app
   opens on its setup screen and contacts nothing.
5. Sign in as the admin, create a package and a dietitian, activate a
   subscription for them; then sign in as that dietitian.

## Tests

```sh
cd nutri_flow && flutter analyze && flutter test
cd NutriFlow-backend && pip install -r requirements-dev.txt && pytest
```

The backend's database tests need a local throwaway Postgres
(`NUTRIFLOW_TEST_DATABASE_URL`); they are skipped without one. Each README
has the details.

## Release builds

App: see "Release builds" in [`nutri_flow/README.md`](nutri_flow/README.md)
(signing, obfuscation, per-platform commands). Backend: a Docker image from
`NutriFlow-backend/Dockerfile`; see its README.

## More documentation

- `docs/architecture.md`: layout, naming, localization and backend conventions.
- `docs/decisions.md`: choices made during release preparation, and why.
- `docs/security-audit.md`: what was checked, what was fixed, and the
  owner's manual checklist (Supabase dashboard settings, key rotation).
- `docs/accounts.md`: accounts, roles, subscriptions and the request gate.
- `docs/release-progress.md`: release-preparation status and open issues.
- `nutrition-planner-spec.md`: the original product specification (some
  of it has since changed: accounts, subscriptions and the exchange
  system were added; see the documents above).
