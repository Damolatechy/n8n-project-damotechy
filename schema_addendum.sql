-- Run AFTER schema.sql. Lets the public signup page read ONLY safe restaurant fields.
-- (The restaurants table itself stays locked by row-level security.)

create or replace view public_restaurant_info as
select slug, name, logo_url, welcome_offer, code_valid_days, country
from restaurants
where active = true;

-- Permissions hardening. MUST run after schema.sql, and after the view above:
-- Supabase's default privileges grant ALL on new public objects to anon,
-- authenticated and service_role, so each grant below is made explicit.
revoke all on public.public_restaurant_info from anon, authenticated;
grant select on public.public_restaurant_info to anon;

-- Dashboard stats: never exposed to anon; RLS applies to whoever queries it.
revoke all on public.dashboard_stats from anon;
alter view public.dashboard_stats set (security_invoker = true);
grant select on public.dashboard_stats to authenticated;
