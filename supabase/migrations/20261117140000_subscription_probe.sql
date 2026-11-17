-- has_active_subscription(uid) answers about ANY account, and as SECURITY
-- DEFINER it reads past the subscriptions RLS. Granted to authenticated
-- (20261115160000_security_review), any active dietitian could ask it
-- about the owner ids that come back with public foods, and learn whose
-- subscription has lapsed or been renewed.
--
-- No policy calls it directly: only definer functions do
-- (is_active_dietitian, check_request, my_status), and those run as their
-- owner, so the caller needs no grant.
revoke execute on function public.has_active_subscription(uuid) from public, anon, authenticated;
grant execute on function public.has_active_subscription(uuid) to service_role;
