-- Restaurant automation: multi-tenant schema for Supabase
-- Paste into Supabase > SQL Editor > Run

create extension if not exists "pgcrypto";

-- 1. Restaurants (one row per client = the config table)
create table if not exists restaurants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text unique not null,               -- used in the QR capture link: /join/<slug>
  logo_url text,
  country text default 'NG',               -- NG, US, UK ...
  channel text not null default 'whatsapp' check (channel in ('whatsapp','sms')),
  owner_phone text,                        -- owner's WhatsApp number (E.164, e.g. +234...)
  owner_user_id uuid references auth.users(id),  -- Supabase login for the dashboard
  hours text,
  menu_text text,                          -- pasted menu used by the Q&A bot
  google_review_link text,
  welcome_offer text default 'Free appetizer on your next visit',
  code_valid_days int default 14,
  winback_days int default 30,
  review_delay_hours int default 2,
  active boolean default true,
  created_at timestamptz default now()
);

-- 2. Guests captured by the QR code
create table if not exists guests (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references restaurants(id) on delete cascade,
  name text not null,
  phone text not null,
  birthday date,
  referred_by uuid references guests(id),  -- bring-a-friend
  welcome_code text,
  code_expires_at timestamptz,
  last_visit_at timestamptz,
  signed_up_at timestamptz default now(),
  opted_out boolean default false,
  unique (restaurant_id, phone)
);
create index if not exists guests_restaurant_idx on guests(restaurant_id);
create index if not exists guests_birthday_idx on guests(restaurant_id, birthday);

-- 3. Event log: every message sent, booking, redemption, review ask
create table if not exists events (
  id bigint generated always as identity primary key,
  restaurant_id uuid not null references restaurants(id) on delete cascade,
  guest_id uuid references guests(id) on delete set null,
  type text not null check (type in (
    'guest_signed_up','code_sent','birthday_sent','booking_made',
    'offer_broadcast','review_requested','review_received',
    'apology_drafted','apology_sent','winback_sent','referral_made',
    'code_redeemed','message_in','message_out'
  )),
  channel text check (channel in ('whatsapp','sms')),
  rating int check (rating between 1 and 5),
  detail jsonb default '{}'::jsonb,
  created_at timestamptz default now()
);
create index if not exists events_restaurant_time_idx on events(restaurant_id, created_at desc);
create index if not exists events_type_idx on events(restaurant_id, type);

-- 4. Slow-day offers: owner types one line, Claude drafts, owner approves, n8n sends
create table if not exists offers (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references restaurants(id) on delete cascade,
  owner_line text not null,                -- e.g. "too many wings"
  draft_text text,                         -- written by Claude
  status text not null default 'pending' check (status in ('pending','approved','sent','rejected')),
  created_at timestamptz default now(),
  sent_at timestamptz
);

-- 5. Automation switches the owner can pause/resume from the dashboard
create table if not exists automations (
  restaurant_id uuid not null references restaurants(id) on delete cascade,
  key text not null check (key in ('welcome_code','birthday','winback','review_request','monday_summary','referral')),
  enabled boolean not null default true,
  primary key (restaurant_id, key)
);

-- Auto-create the 6 switches for each new restaurant
create or replace function seed_automations() returns trigger as $$
begin
  insert into automations (restaurant_id, key)
  select new.id, k from unnest(array['welcome_code','birthday','winback','review_request','monday_summary','referral']) as k
  on conflict do nothing;
  return new;
end; $$ language plpgsql;

drop trigger if exists restaurants_seed_automations on restaurants;
create trigger restaurants_seed_automations
after insert on restaurants
for each row execute function seed_automations();

-- Row-level security: owners only see their own restaurant's data.
-- n8n uses the service_role key, which bypasses RLS.
alter table restaurants enable row level security;
alter table guests enable row level security;
alter table events enable row level security;
alter table offers enable row level security;
alter table automations enable row level security;

create policy "owner reads own restaurant" on restaurants
  for select using (owner_user_id = auth.uid());
create policy "owner updates own restaurant" on restaurants
  for update using (owner_user_id = auth.uid());

create policy "owner reads own guests" on guests
  for select using (restaurant_id in (select id from restaurants where owner_user_id = auth.uid()));

create policy "owner reads own events" on events
  for select using (restaurant_id in (select id from restaurants where owner_user_id = auth.uid()));

create policy "owner manages own offers" on offers
  for all using (restaurant_id in (select id from restaurants where owner_user_id = auth.uid()))
  with check (restaurant_id in (select id from restaurants where owner_user_id = auth.uid()));

create policy "owner manages own automations" on automations
  for all using (restaurant_id in (select id from restaurants where owner_user_id = auth.uid()))
  with check (restaurant_id in (select id from restaurants where owner_user_id = auth.uid()));

-- Dashboard stats view (last 30 days)
create or replace view dashboard_stats as
select
  r.id as restaurant_id,
  (select count(*) from guests g where g.restaurant_id = r.id) as total_guests,
  (select count(*) from guests g where g.restaurant_id = r.id and g.signed_up_at > now() - interval '7 days') as new_guests_7d,
  (select count(*) from events e where e.restaurant_id = r.id and e.type in ('code_sent','birthday_sent','offer_broadcast','winback_sent','review_requested','message_out') and e.created_at > now() - interval '30 days') as messages_30d,
  (select count(*) from events e where e.restaurant_id = r.id and e.type = 'booking_made' and e.created_at > now() - interval '30 days') as bookings_30d,
  (select count(*) from events e where e.restaurant_id = r.id and e.type = 'code_redeemed' and e.created_at > now() - interval '30 days') as redemptions_30d,
  (select count(*) from events e where e.restaurant_id = r.id and e.type = 'review_requested' and e.created_at > now() - interval '30 days') as reviews_requested_30d,
  (select round(avg(rating)::numeric, 1) from events e where e.restaurant_id = r.id and e.type = 'review_received' and e.created_at > now() - interval '30 days') as avg_rating_30d
from restaurants r;

-- Demo restaurant (safe to delete later)
insert into restaurants (name, slug, country, channel, hours, menu_text, welcome_offer)
values ('Corner Table (Demo)', 'corner-table-demo', 'US', 'whatsapp', 'Mon-Sun 11am-10pm',
        'Wings, burgers, pasta, desserts. Vegetarian options available. Ask staff about allergens.',
        'Free appetizer on your next visit')
on conflict (slug) do nothing.
