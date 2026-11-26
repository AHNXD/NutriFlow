-- ============================================================================
-- PDF style defaults for new plans (post-release 1, item 5).
--
-- A new plan starts in the brand design (Fresh Ink) and the brand colours
-- ('nutriflow', NutriFlow-backend/app/themes.py). Only the column defaults
-- change: existing rows keep the layout and colours they were saved with,
-- and the older ids still print (the backend keeps every one of them).
-- The app sends both values when it creates a plan; the defaults cover any
-- other insert (a plan created from SQL, an older app build).
-- ============================================================================

alter table public.plans alter column theme set default 'nutriflow';
alter table public.plans alter column pdf_layout set default 'fresh_ink';
