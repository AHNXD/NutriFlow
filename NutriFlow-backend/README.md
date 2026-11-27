# NutriFlow backend (FastAPI)

The server side of NutriFlow. It does what the app must not do with its own
(publishable) key:

- renders a plan as an Arabic, right-to-left PDF (WeasyPrint, Jinja2);
- creates dietitian accounts and resets, disables or enables them (admin);
- changes a user's password and clears a forced change.

Everything else (patients, plans, foods, libraries, subscriptions) the app
reads and writes directly in Supabase, under row-level security. The
service talks to Supabase over REST with the **service-role key**, so it
runs on a server only, never in the app.

Python 3.12. Lint and format with ruff (`pyproject.toml`). Errors are
always `{"detail": {"code": ..., "message": ...}}`.

## Endpoints

| Route | Who | What |
|---|---|---|
| `POST /generate-plan-pdf` | the plan's dietitian | Body `{"plan_id": "<uuid>"}`, returns `application/pdf`. Always needs `Authorization: Bearer <Supabase access token>`; the plan is read **as the caller** (RLS decides; 404 when they cannot see it, 402 when their subscription has ended). Limits: 20 exports a minute per token and per account, one at a time per account (429 `export_in_progress`), plans past the size limits refused before rendering (413 `plan_too_large`, `app/plan_limits.py`), renders killed after `PDF_RENDER_TIMEOUT_SECONDS` (504 `pdf_render_timeout`). |
| `POST /admin/dietitians` | admin | Creates a dietitian; returns the temporary password once. |
| `POST /admin/dietitians/{id}/disable`, `/enable`, `/reset-password` | admin | A reset or disable ends that account's sessions. |
| `POST /account/password` | signed-in user | Sets a new password and clears the forced change (rate limited; refuses the temporary password; an ordinary change needs `current_password`; other sessions end). |
| `GET /health`, `GET /` | anyone | `{"status": "ok"}`, for keep-alive pings. |
| `/docs`, `/redoc`, `/openapi.json` | | Off unless `ENABLE_API_DOCS=true` (local development only). |

PDF exports fetch images only from the project's own public Storage
buckets (`app/fetch_policy.py`: exact host, `recipe-images` or
`dietitian-logo`, no redirects, JPEG/PNG/WebP bytes only). Rate limits are
per server instance (in memory).

## Environment variables

Read by `app/config.py` from the environment or a local `.env` file
(git-ignored; start from `.env.example`).

| Variable | Default | What it is |
|---|---|---|
| `SUPABASE_URL` | required | The project URL, `https://<project>.supabase.co`. |
| `SUPABASE_SERVICE_ROLE_KEY` | required | The **secret** / service-role key (Supabase dashboard → Project Settings → API Keys). Bypasses RLS: only on the server, never in the app or in git. |
| `SUPABASE_ANON_KEY` | required for PDFs | The publishable key (the one the app uses). The PDF route checks the caller's access with it. |
| `ALLOWED_ORIGINS` | empty | Browser origins allowed to call the service (CORS), comma-separated exact origins such as `https://app.example.com`. Empty sends no CORS headers; the Android/iOS/desktop apps do not need any. `*` only for a web build served from origins you cannot list. A malformed entry stops the service at start. |
| `ENABLE_API_DOCS` | `false` | Serves `/docs`, `/redoc`, `/openapi.json`. Leave off in production. |
| `PDF_RENDER_TIMEOUT_SECONDS` | `100` | A render still running after this is killed (the app gives up at 120 s). |
| `PDF_MAX_CONCURRENT_RENDERS` | `2` | Renders at once across all accounts; each is a process of 100-200 MB. |
| `PDF_RENDER_QUEUE_SECONDS` | `15` | How long an export waits for a render slot before 503 `pdf_busy`. |
| `PORT` | `8000` | Port in the Docker image. |
| `ADMIN_EMAIL`, `ADMIN_PASSWORD`, `ADMIN_NAME` | | Only for `python -m app.cli create-admin`; set them in the shell for that one command, not in `.env`. |

## Run locally

WeasyPrint needs Pango, Cairo and GDK-Pixbuf from the operating system:

```sh
brew install pango gdk-pixbuf libffi            # macOS
sudo apt-get install libpango-1.0-0 libpangocairo-1.0-0 libpangoft2-1.0-0 \
  libharfbuzz-subset0 libgdk-pixbuf2.0-0 libffi-dev shared-mime-info   # Debian/Ubuntu
```

Then:

```sh
python3.12 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # fill in the three SUPABASE_* values of a dev project
uvicorn app.main:app --reload
curl http://127.0.0.1:8000/health
```

On Apple Silicon, if Python cannot find the Homebrew libraries
(`OSError: cannot load library 'libgobject-2.0-0'`), prefix the command
with `DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib`. With a python.org
interpreter, if image fetches fail with `CERTIFICATE_VERIFY_FAILED`, prefix
it with `SSL_CERT_FILE="$(python -c 'import certifi; print(certifi.where())')"`.

### Database

`../supabase/schema.sql` builds the base schema; every file in
`../supabase/migrations/` is applied after it, in filename order (owners
and RLS, patients, accounts, subscriptions, food visibility, meal order,
storage and input limits, security fixes, patient measurements and the
dietitian's custom measurement fields). Re-running `schema.sql` later
is safe. Always try migrations on a dev database first.

In the Supabase dashboard of the project: turn sign-ups off, set the
access-token expiry to 900 s, keep refresh-token rotation on (see
`../docs/security-audit.md` for the full manual checklist).

### The first admin

Accounts are created by people, never by sign-up. The very first one, an
admin, comes from the command line (`app/cli.py`), with the service's own
`SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY`:

```sh
ADMIN_EMAIL=owner@example.com ADMIN_PASSWORD='12 to 72 bytes' ADMIN_NAME='Clinic owner' \
  python -m app.cli create-admin
# admin created: <uuid>
```

It refuses an email that already has an account and never prints the
password. That admin then signs in to the app and creates packages,
dietitians and their subscriptions. A database that holds rows from before
accounts existed can hand them to a dietitian (foods go to the admin's
shared bank):

```sh
python -m app.cli assign-existing-data --dietitian-id <uuid>
```

Accounts, roles, subscriptions and the request gate are described in
[`../docs/accounts.md`](../docs/accounts.md).

## Tests

```sh
pip install -r requirements-dev.txt
DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib pytest -q     # the prefix is for macOS only
ruff check app tests tools && ruff format --check app tests tools
pip-audit -r requirements.txt
```

The database tests (schema, migrations, RLS, every RPC) need a local
throwaway Postgres; without one they are skipped. Either install
`pgserver` (embedded; Python 3.13 or older) or point
`NUTRIFLOW_TEST_DATABASE_URL` at a local server, for example:

```sh
docker run -d --name nutriflow-test-pg -e POSTGRES_PASSWORD=localtest \
  -p 127.0.0.1:55432:5432 postgres:16-alpine
NUTRIFLOW_TEST_DATABASE_URL=postgresql://postgres:localtest@127.0.0.1:55432/postgres pytest -q
```

Never point it at a shared or production database: each test creates and
drops databases.

## PDF designs and palettes

A plan's export has two independent settings on `plans`:

| Column | Meaning | Catalog |
|---|---|---|
| `pdf_layout` | the design: page composition, typography, how a meal is drawn | `app/layouts.py` (6: `fresh_ink`, the app's brand design, plus `aurora`, `editorial`, `minimal`, `bloom`, `noir`) |
| `theme` | the palette | `app/themes.py` (5 offered: `nutriflow`, the brand colours and the default, plus `terracotta`, `amber`, `berry`, `graphite`; 8 older ids still print for plans saved with them) |

Any design renders in any palette. Both catalogs are mirrored in the app
(`nutri_flow/lib/features/pdf_preview/pdf_layout.dart`, `nutri_flow/lib/theme/pdf_theme.dart`) and the ids
must match. `app/pdf_palettes.py` is generated from the app's palette
(`nutri_flow/tool/gen_ink_palettes.py --python`, seeds in
`nutri_flow/tool/palette_seeds.json`); do not edit it by hand.

Each design is a directory `app/templates/layouts/<id>/` with `cover.html`,
`day.html`, `notes.html` and `styles.css` (plus `portions.css` for the
portions and mixed styles); adding one is a new directory plus an entry
in `layouts.py`. Shared rules (breaks, RTL isolation, the meal grid) are
in `app/templates/shared.css`. **Read the comment at the top of
`shared.css` before touching a stylesheet:** WeasyPrint silently drops
logical properties, `box-shadow`, flex `gap` and more.

The page geometry is shared, and a layout never sets it:

- **One margin token**, `PAGE_MARGIN_MM = 15` in `app/pdf_tokens.py`,
  with the boxes built on it (the 16 mm header band, the footer row, the
  logo and photo boxes, the watermark box). `app/templates/page_geometry.css`
  is rendered from those values (the Jinja global `nf`) and included
  last by `base.html`. It sets every `@page` margin as literal
  millimetres, because WeasyPrint's `var()` does not reach `@page`. It
  also sets the cover padding and `.page.numbered`'s min-height, which
  must equal 297 mm minus the content margins or WeasyPrint drops the
  rest of the document. In-page CSS uses `--nf-margin`,
  `--nf-content-top/-bottom`, `--nf-cover-bottom` and `--nf-photo-w/-h`.
  Nothing that reads as content comes nearer than the token to any edge.
  Only backgrounds and decorations bleed.
- **Shared macros**, `app/templates/partials/page_kit.html`:
  - `logo_box(nf_logo, main, second, size="header"|"cover", tile=false)`:
    the clinic logo fitted (contain) and centred in a fixed 30 x 14 mm
    box (48 x 24 mm on the cover). Without a logo the box sets the
    clinic's name (the footer already carries the app's lockup); only
    with no name at all, the NutriFlow mark. The logo's empty transparent
    margins are trimmed when it is prepared (`app/logo_image.py`).
  - `photo(url)` / `with_photo(url, side)`: every meal photo, 32 x 24 mm,
    cover-cropped, with a 2.5 mm radius and a hairline. In a plan with
    photos, a dish without one gets a drawn plate in the same box
    (`pdf_renderer._photo_placeholder`); a plan without photos prints
    none.
  - `running_header()`: the header that repeats on every content
    sheet, continuation sheets included, with `cont_mark()` ("· تابع")
    on the sheets a day or a notes page continues onto.

  The watermark is the content pages' background (grey, 5%, fitted in a
  90 mm box and centred on the sheet), so cards and photos cover it. The
  body paints no background of its own, or it would hide it. The
  patient's whole name prints in the header, in a patient block of one
  fixed width (`HEADER_PATIENT_MM`); a long name prints smaller on two
  balanced lines (`balanced_lines`). Free text prints with Western digits,
  each number tied to the word after it (the environment's `finalize`).
  An ingredient's quantity never wraps apart from its item, and a line of
  30 characters or fewer never wraps at all. A mixed day's dish card
  sets the method beside the ingredients; a meal's further dish reads
  "مع الغداء". White full-bleed pages (`layouts.py` `white_pages`) take
  the flat footer.

  A layout styles the hooks, never the boxes' size, crop or margins.
- `tests/test_pdf_geometry.py` enforces all of this. It checks that no
  layout sets page spacing, that every text and image box in every
  sample case is at least the token from each edge, that the header and
  footer appear on every content sheet, and that the logo fit, the photo
  box and the break rules hold. The document is always
`dir="rtl"`. Fonts are bundled in `app/fonts/` (Cairo, Alexandria, IBM
Plex Sans Arabic, all SIL OFL), so rendering never needs the network.

New plans start in `fresh_ink` with `nutriflow` (migration
`20261120130000_pdf_style_defaults`). Fresh Ink always prints in the
brand colours, whatever the plan's `theme`. An unknown layout id prints
as `aurora`, an unknown colour as `nutriflow`.

Preview without a database (dev requirements; on macOS prefix
`DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib`):

```sh
python tools/preview_pdf.py                 # every design, brand colours
python tools/preview_pdf.py --layout noir --theme berry --png
python tools/preview_pdf.py --all-themes    # every offered colour (--legacy: the older ids too)
python tools/preview_pdf.py --style portions
python tools/rasterize.py /tmp/nutriflow-previews/noir-berry.pdf
```

Every tool renders the same sample plan, `tools/sample_context.py`:
realistic Arabic days, macro targets, drinks, supplements, and food photos
and a clinic logo drawn in memory and embedded as `data:` URIs (the PDF
fetch policy refuses local files, so a `file://` image would be left out).
PDFs land in `/tmp/nutriflow-previews/`; `--png` (or `tools/rasterize.py
<pdf>`) writes each page as a PNG on white.

### Review samples (generated)

`docs/pdf-samples/` holds every design in the four cases the owner asked
for:
- a wide logo with a long Arabic name and a plan of 6+ pages;
- a tall logo with no food photos;
- a square logo on flat white with a portions-heavy day;
- no logo with a single-meal day and no support contact.

Each case is a PDF plus one PNG per page. The folder is written from the
real renderer by:

```sh
python tools/make_pdf_samples.py                       # the committed folder (120 dpi, palette PNGs)
python tools/make_pdf_samples.py --review-dir /tmp/pdf-review --dpi 150   # full-colour pages to review
python tools/make_pdf_samples.py --layout noir --case no-logo-single-meal
```

The output is deterministic: there is no render date, and font subsets
get a fixed `SOURCE_DATE_EPOCH`. A re-run with unchanged templates
therefore changes nothing, and a template change shows up as a diff of
the pages. Re-run it after a template change and look at the pages.
`docs/pdf-samples/README.md` lists the cases and colours.

### Design thumbnails (generated)

The app's export sheet shows a thumbnail of each design in each offered
colour. They are rendered from the real templates, never drawn by hand:

```sh
python tools/render_thumbnails.py
```

renders the sample plan through `render_plan_pdf` for every design and
offered colour (Fresh Ink once, in `nutriflow`), puts the cover (right) and
the first day page (left) side by side on white (720 x 492 px WebP, twice
the export sheet's card size so phones never scale one up, under 45 KB
each) and writes `nutri_flow/assets/pdf_thumbnails/<layout>-<theme>.webp`
plus `manifest.json` (`inputs_sha256`, `tool_version`, `entries`). The hash
covers `app/templates/`, `themes.py`, `layouts.py`, `pdf_palettes.py`,
`pdf_renderer.py`, `pdf_tokens.py`, `fetch_policy.py`, `app/fonts/`, the sample plan,
`tools/rasterize.py`, the tool itself, and the pinned WeasyPrint, pypdfium2
and Pillow versions in the requirements files (only those pins: a new
linter does not change a picture). `tests/test_pdf_thumbnails.py` fails
while the images are stale: after changing any of those, run the tool and
commit the images. The output is byte-for-byte the same on every run.

## Release build (Docker)

```sh
docker build -t nutriflow-backend .
docker run --rm -p 8000:8000 --env-file .env nutriflow-backend
```

The image (`Dockerfile`) is Python 3.12 on Debian 12 with WeasyPrint's
system libraries, runs as an unprivileged user with read-only code, and
listens on `$PORT`. Any container host works (it was set up for Render's
free tier: root directory `NutriFlow-backend`, runtime Docker, the
variables above). Deploying is the owner's job. On a free Render instance
the service sleeps after about 15 minutes idle, so the next export waits
30-60 s; a free Supabase project pauses after 7 days without API activity
(`/health` does not touch Supabase, so it does not prevent that; a
scheduled request to the project's REST API does).
