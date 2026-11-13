-- ============================================================================
-- Daily targets on plans, written by the app's calculator ("Use in a plan")
-- and printed by the PDF. Additive; all nullable.
-- ============================================================================

alter table plans add column if not exists target_kcal int
  check (target_kcal between 500 and 10000);
alter table plans add column if not exists target_protein_g int
  check (target_protein_g between 0 and 1000);
alter table plans add column if not exists target_carb_g int
  check (target_carb_g between 0 and 1000);
alter table plans add column if not exists target_fat_g int
  check (target_fat_g between 0 and 1000);

-- Backfill from the calculator's text in general_notes, the only place the
-- app could keep them before ("السعرات المستهدفة: 1850 …",
-- "بروتين 120 غ · كارب 190 غ · دهون 60 غ"). Out-of-range values stay null.
-- Idempotent: only fills columns that are still empty.
with parsed as (
  select id,
    substring(general_notes from 'السعرات المستهدفة:\s*([0-9]+)')::int as kcal,
    substring(general_notes from 'بروتين\s+([0-9]+)\s*غ')::int as protein,
    substring(general_notes from 'كارب\s+([0-9]+)\s*غ')::int as carb,
    substring(general_notes from 'دهون\s+([0-9]+)\s*غ')::int as fat
  from plans
  where general_notes like '%السعرات المستهدفة:%'
)
update plans p set
  target_kcal = coalesce(p.target_kcal, case when parsed.kcal between 500 and 10000 then parsed.kcal end),
  target_protein_g = coalesce(p.target_protein_g, case when parsed.protein between 0 and 1000 then parsed.protein end),
  target_carb_g = coalesce(p.target_carb_g, case when parsed.carb between 0 and 1000 then parsed.carb end),
  target_fat_g = coalesce(p.target_fat_g, case when parsed.fat between 0 and 1000 then parsed.fat end)
from parsed
where p.id = parsed.id;
