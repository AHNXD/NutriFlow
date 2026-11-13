-- ============================================================================
-- Clinic contact details, printed on every PDF beside the name and logo.
-- Additive; all nullable.
-- ============================================================================

alter table dietitian_profile add column if not exists phone text
  check (length(phone) <= 40);
alter table dietitian_profile add column if not exists email text
  check (email is null or (length(email) <= 254 and email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'));
alter table dietitian_profile add column if not exists address text
  check (length(address) <= 300);
