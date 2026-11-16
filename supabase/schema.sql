-- ============================================================================
-- NutriFlow — Supabase schema (v1)
-- ============================================================================
-- Run this once against a fresh Supabase project (SQL Editor, or
-- `supabase db push` if you set up the CLI). Safe to re-run: every statement
-- is guarded with IF NOT EXISTS / OR REPLACE where possible.
--
-- The permissive v1 policies below exist only for a database that has not
-- had the migrations yet. Once supabase/migrations/ have run (accounts,
-- ownership, RLS) they are skipped on any re-run: the migrations own every
-- policy. Never recreate them by hand.
-- ============================================================================

create extension if not exists pgcrypto;

-- ========== helper: auto-update updated_at ==========
create or replace function set_updated_at()
returns trigger as $$
begin
  new.updated_at = now();
  return new;
end;
$$ language plpgsql;

-- ========== بنك الأكلات (Recipe bank) ==========
create table if not exists recipes (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  meal_type text not null check (meal_type in ('breakfast','lunch','dinner','snack','salad','drink')),
  image_url text,
  ingredients jsonb not null default '[]',   -- [{ "item": "زبادي يوناني", "amount": "300", "unit": "غ" }]
  steps text[] not null default '{}',        -- كل عنصر = خطوة
  tip text,                                  -- نصيحة اختيارية خاصة بالوصفة
  tags text[] default '{}',                  -- مثل: عالي بروتين، صيام متقطع، نباتي
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
create index if not exists idx_recipes_meal_type on recipes (meal_type);
create index if not exists idx_recipes_name on recipes using gin (to_tsvector('simple', name));
drop trigger if exists trg_recipes_updated_at on recipes;
create trigger trg_recipes_updated_at before update on recipes
  for each row execute function set_updated_at();

-- ========== بنك النصائح والرسائل التحفيزية ==========
create table if not exists tips (
  id uuid primary key default gen_random_uuid(),
  text text not null,
  category text default 'general',           -- general / hunger / hydration / motivation
  created_at timestamptz default now()
);

create table if not exists motivational_messages (
  id uuid primary key default gen_random_uuid(),
  text text not null,                        -- عنوان اليوم التحفيزي
  created_at timestamptz default now()
);

-- ========== بنك المشروبات المساعدة ==========
create table if not exists helper_drinks (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  ingredients jsonb not null default '[]',
  steps text[] not null default '{}',
  timing text,                                -- "مرة يوميًا بعد الغداء بساعة"
  created_at timestamptz default now()
);

-- ========== بنك المكملات الغذائية ==========
create table if not exists supplements (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  default_dose text,
  default_timing text,
  default_notes text,
  created_at timestamptz default now()
);

-- ========== بنك الأطعمة المسموحة / الممنوعة (Global) ==========
create table if not exists food_lists (
  id uuid primary key default gen_random_uuid(),
  list_type text not null check (list_type in ('allowed','forbidden')),
  category text not null,      -- بروتينات / دهون صحية / خضار / ألبان / سكريات
  item text not null,
  created_at timestamptz default now()
);
create index if not exists idx_food_lists_type on food_lists (list_type);

-- ========== بنك الحصص الغذائية (Global) ==========
-- أصناف مُقوَّمة بالحصص لا بالوصفات: "بيضتان = حصتان بروتين". هذا البنك
-- هو ما تُبنى منه خطط الحصص، مقابل جدول recipes الذي تُبنى منه خطط
-- الوصفات.
--
-- `exchanges` مصفوفة jsonb لا عمودَين (مجموعة + عدد)، لأن الصنف الواحد قد
-- يقع في أكثر من مجموعة: شريحة البيتزا نشويات وبروتين ودهون في الوقت
-- نفسه، وضغطها في مجموعة واحدة يُخطئ تقويم كل خطة تدخلها.
--   [{"group":"meat","count":2},{"group":"fat","count":1}]
-- قيم group معرّفة في nutri_flow/lib/core/nutrition/exchange_math.dart
-- (ExchangeGroup.value) ويجب أن تبقى متطابقة.
create table if not exists exchange_foods (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  household_measure text,      -- المقياس المنزلي: "٢ حبة" / "كوب"
  grams numeric,               -- وزن نفس الحصة، لمن يفضّل الوزن
  exchanges jsonb not null default '[]'::jsonb,
  notes text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
create index if not exists idx_exchange_foods_name on exchange_foods (name);
drop trigger if exists trg_exchange_foods_updated_at on exchange_foods;
create trigger trg_exchange_foods_updated_at before update on exchange_foods
  for each row execute function set_updated_at();

-- ========== ملف الأخصائية (شعار + اسم يُستخدمان في كل ملفات PDF) ==========
-- صف واحد فقط (single-user app) — التطبيق يقرأ/يحدّث نفس الصف دائمًا.
create table if not exists dietitian_profile (
  id uuid primary key default gen_random_uuid(),
  name text,
  logo_url text,
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
drop trigger if exists trg_dietitian_profile_updated_at on dietitian_profile;
create trigger trg_dietitian_profile_updated_at before update on dietitian_profile
  for each row execute function set_updated_at();

-- ========== الخطة الأسبوعية ==========
create table if not exists plans (
  id uuid primary key default gen_random_uuid(),
  patient_name text not null,
  dietitian_name text not null,
  duration_days int not null default 7,
  fasting_hours int,                          -- مثال: 16
  fasting_notes text,
  general_notes text,                         -- ملاحظات عامة (البروتين، الوزن، إلخ)
  -- لون قالب PDF لهذه الخطة — القيم المتاحة معرّفة في NutriFlow-backend/app/themes.py
  -- ولوحة الألوان في nutri_flow/lib/theme/pdf_themes.dart (يجب أن يبقيا متطابقين).
  theme text not null default 'emerald',
  -- الرسالة الختامية في آخر صفحة من الـPDF. تُختار من بنك النصائح (tips)
  -- ويُنسخ نصّها هنا — نفس أسلوب plan_days.motivational_text — حتى لا
  -- تتغيّر خطة صادرة سابقًا إذا عُدّلت النصيحة أو حُذفت من البنك.
  -- NULL يعني استخدام الرسالة الافتراضية المعرّفة في pdf_renderer.py.
  closing_message text,
  -- ختم شعار الأخصائي/ة كعلامة مائية خلف محتوى الصفحات (توثيق الملكية).
  -- اختياري لكل خطة: بعض الشعارات لا تتناسب ألوانها مع كل قالب، فيمكن
  -- الاكتفاء بظهور الشعار على صفحة الغلاف.
  logo_watermark boolean not null default true,
  -- تصميم قالب PDF (شكل الصفحات) — مستقل تمامًا عن اللون أعلاه، أي تصميم
  -- يعمل مع أي لون. القيم معرّفة في NutriFlow-backend/app/layouts.py
  -- وفي nutri_flow/lib/theme/pdf_layouts.dart (يجب أن يبقيا متطابقين).
  pdf_layout text not null default 'aurora',
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);
drop trigger if exists trg_plans_updated_at on plans;
create trigger trg_plans_updated_at before update on plans
  for each row execute function set_updated_at();

-- Migration guard: `create table if not exists` above only helps on a brand
-- new database — an already-deployed `plans` table needs the column added
-- explicitly.
alter table plans add column if not exists theme text not null default 'emerald';
alter table plans add column if not exists closing_message text;
alter table plans add column if not exists logo_watermark boolean not null default true;
alter table plans add column if not exists pdf_layout text not null default 'aurora';

create table if not exists plan_days (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid references plans(id) on delete cascade,
  day_number int not null,                    -- 1..duration_days
  motivational_text text,                     -- عنوان اليوم التحفيزي المخصص
  unique (plan_id, day_number)
);
create index if not exists idx_plan_days_plan on plan_days (plan_id);

create table if not exists plan_meals (
  id uuid primary key default gen_random_uuid(),
  plan_day_id uuid references plan_days(id) on delete cascade,
  meal_type text not null check (meal_type in ('breakfast','lunch','dinner','salad','snack')),
  recipe_id uuid references recipes(id) on delete set null,  -- nullable لو أُدخلت يدويًا
  custom_name text,
  custom_ingredients jsonb,                   -- override للمقادير الأصلية إذا عدّلت الكمية
  custom_steps text[],
  custom_image_url text,                      -- صورة لوجبة مُدخلة يدويًا (بلا وصفة من البنك)
  sort_order int default 0
);
alter table plan_meals add column if not exists custom_image_url text;
create index if not exists idx_plan_meals_day on plan_meals (plan_day_id);

create table if not exists plan_drinks (
  plan_id uuid references plans(id) on delete cascade,
  drink_id uuid references helper_drinks(id) on delete cascade,
  primary key (plan_id, drink_id)
);

-- أصناف المسموح/الممنوع المختارة لهذه الخطة تحديدًا. قبل هذا الجدول كانت
-- كل خطة تعرض جدول food_lists كاملًا، فتخرج كل الخطط بنفس القوائم.
-- لا يوجد سلوك احتياطي مقصود: خطة بلا اختيارات تعني أن صفحة المسموح
-- والممنوع لا تظهر في ملف الـPDF إطلاقًا.
create table if not exists plan_food_lists (
  plan_id uuid references plans(id) on delete cascade,
  food_list_id uuid references food_lists(id) on delete cascade,
  primary key (plan_id, food_list_id)
);
create index if not exists idx_plan_food_lists_plan on plan_food_lists (plan_id);

create table if not exists plan_supplements (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid references plans(id) on delete cascade,
  supplement_id uuid references supplements(id) on delete set null,
  dose text,
  timing text,
  notes text
);
create index if not exists idx_plan_supplements_plan on plan_supplements (plan_id);

-- ============================================================================
-- Row Level Security — v1 permissive policies (see header note above)
-- ============================================================================
-- Once accounts exist (migration 20261115100000) the migrations own every
-- policy: re-running this file must not recreate these permissive ones,
-- since Postgres ORs policies and they would reopen every row to the anon
-- key. Each block below is skipped on such a database.
do $$
declare
  t text;
begin
  if to_regclass('public.accounts') is not null then
    return;
  end if;
  foreach t in array array[
    'recipes','tips','motivational_messages','helper_drinks','supplements',
    'food_lists','exchange_foods','plans','plan_days','plan_meals','plan_drinks',
    'plan_supplements','plan_food_lists','dietitian_profile'
  ]
  loop
    execute format('alter table %I enable row level security;', t);
    execute format('drop policy if exists "allow_all_v1" on %I;', t);
    -- TIGHTEN LATER: replace `true` with `auth.uid() is not null` once
    -- Supabase Auth is wired up in the Flutter app.
    execute format(
      'create policy "allow_all_v1" on %I for all using (true) with check (true);', t
    );
  end loop;
end $$;

-- ============================================================================
-- Storage — recipe images
-- ============================================================================
insert into storage.buckets (id, name, public)
values ('recipe-images', 'recipe-images', true)
on conflict (id) do nothing;

do $$
begin
  if to_regclass('public.accounts') is not null then
    return; -- the accounts migration owns these policies now
  end if;
  drop policy if exists "recipe_images_public_read" on storage.objects;
  create policy "recipe_images_public_read" on storage.objects
    for select using (bucket_id = 'recipe-images');
  drop policy if exists "recipe_images_write_v1" on storage.objects;
  create policy "recipe_images_write_v1" on storage.objects
    for all using (bucket_id = 'recipe-images') with check (bucket_id = 'recipe-images');
end $$;

-- ============================================================================
-- Storage — dietitian's clinic logo
-- ============================================================================
insert into storage.buckets (id, name, public)
values ('dietitian-logo', 'dietitian-logo', true)
on conflict (id) do nothing;

do $$
begin
  if to_regclass('public.accounts') is not null then
    return; -- the accounts migration owns these policies now
  end if;
  drop policy if exists "dietitian_logo_public_read" on storage.objects;
  create policy "dietitian_logo_public_read" on storage.objects
    for select using (bucket_id = 'dietitian-logo');
  drop policy if exists "dietitian_logo_write_v1" on storage.objects;
  create policy "dietitian_logo_write_v1" on storage.objects
    for all using (bucket_id = 'dietitian-logo') with check (bucket_id = 'dietitian-logo');
end $$;
