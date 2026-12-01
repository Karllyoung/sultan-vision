-- Sultan Vision initial production foundation schema.
-- Apply only after reviewing in the intended Supabase project.
-- Browser clients must never receive the service-role key.

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Sultan Vision member',
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.user_settings (
  user_id uuid primary key references auth.users (id) on delete cascade,
  language text not null default 'en' check (language in ('en', 'ms')),
  theme text not null default 'dark' check (theme in ('dark', 'light', 'system')),
  email_notifications_enabled boolean not null default true,
  product_notifications_enabled boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.reward_claims (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  claim_type text not null check (claim_type in ('welcome', 'daily')),
  claim_date date not null,
  created_at timestamptz not null default now()
);

create unique index reward_claims_one_welcome_per_user
  on public.reward_claims (user_id) where claim_type = 'welcome';
create unique index reward_claims_one_daily_per_utc_date
  on public.reward_claims (user_id, claim_date) where claim_type = 'daily';

create table public.reward_ledger (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  claim_id uuid unique references public.reward_claims (id) on delete restrict,
  points_delta integer not null check (points_delta <> 0),
  reason text not null check (reason in ('welcome_bonus', 'daily_reward', 'admin_adjustment', 'redemption', 'reversal')),
  metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata) = 'object'),
  created_at timestamptz not null default now()
);
create index reward_ledger_user_created_idx on public.reward_ledger (user_id, created_at desc);

create table public.memberships (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  plan text not null check (plan in ('free', 'premium')),
  status text not null check (status in ('trialing', 'active', 'past_due', 'canceled', 'unpaid', 'incomplete', 'expired')),
  provider text not null check (provider in ('manual', 'stripe', 'apple', 'google')),
  provider_subscription_id text,
  current_period_start timestamptz,
  current_period_end timestamptz,
  cancel_at_period_end boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (provider, provider_subscription_id),
  check (current_period_end is null or current_period_start is null or current_period_end >= current_period_start)
);
create index memberships_user_period_idx on public.memberships (user_id, current_period_end desc);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  category text not null default 'product' check (category in ('account', 'rewards', 'membership', 'product', 'system')),
  title text not null check (length(title) between 1 and 200),
  body text not null check (length(body) between 1 and 5000),
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_created_idx on public.notifications (user_id, created_at desc);

create table public.saved_presets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (length(name) between 1 and 80),
  settings jsonb not null check (jsonb_typeof(settings) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, name)
);
create index saved_presets_user_updated_idx on public.saved_presets (user_id, updated_at desc);

create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();
create trigger user_settings_set_updated_at
  before update on public.user_settings
  for each row execute function public.set_updated_at();
create trigger memberships_set_updated_at
  before update on public.memberships
  for each row execute function public.set_updated_at();
create trigger saved_presets_set_updated_at
  before update on public.saved_presets
  for each row execute function public.set_updated_at();

create function public.handle_new_auth_user()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  welcome_claim_id uuid;
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(nullif(btrim(new.raw_user_meta_data ->> 'display_name'), ''), 'Sultan Vision member')
  )
  on conflict (id) do nothing;

  insert into public.user_settings (user_id)
  values (new.id)
  on conflict (user_id) do nothing;

  insert into public.reward_claims (user_id, claim_type, claim_date)
  values (new.id, 'welcome', (now() at time zone 'utc')::date)
  on conflict (user_id) where claim_type = 'welcome' do nothing
  returning id into welcome_claim_id;

  if welcome_claim_id is not null then
    insert into public.reward_ledger (user_id, claim_id, points_delta, reason, metadata)
    values (new.id, welcome_claim_id, 500, 'welcome_bonus', '{"source":"signup"}'::jsonb);
  end if;

  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_auth_user();

create function public.claim_daily_reward()
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  current_user_id uuid := auth.uid();
  claim_day date := (now() at time zone 'utc')::date;
  new_claim_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  insert into public.reward_claims (user_id, claim_type, claim_date)
  values (current_user_id, 'daily', claim_day)
  on conflict (user_id, claim_date) where claim_type = 'daily' do nothing
  returning id into new_claim_id;

  if new_claim_id is null then
    return jsonb_build_object('claimed', false, 'claim_date', claim_day);
  end if;

  insert into public.reward_ledger (user_id, claim_id, points_delta, reason, metadata)
  values (current_user_id, new_claim_id, 50, 'daily_reward', jsonb_build_object('claim_date', claim_day));

  return jsonb_build_object('claimed', true, 'points', 50, 'claim_date', claim_day);
end;
$$;

-- Clients may read their own reward history, but only trusted functions/services write it.
alter table public.profiles enable row level security;
alter table public.user_settings enable row level security;
alter table public.reward_claims enable row level security;
alter table public.reward_ledger enable row level security;
alter table public.memberships enable row level security;
alter table public.notifications enable row level security;
alter table public.saved_presets enable row level security;

create policy profiles_select_own on public.profiles
  for select to authenticated using ((select auth.uid()) = id);
create policy profiles_update_own on public.profiles
  for update to authenticated using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

grant update (display_name, avatar_url) on public.profiles to authenticated;

grant select, insert, update, delete on public.user_settings to authenticated;
create policy user_settings_select_own on public.user_settings
  for select to authenticated using ((select auth.uid()) = user_id);
create policy user_settings_insert_own on public.user_settings
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy user_settings_update_own on public.user_settings
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy user_settings_delete_own on public.user_settings
  for delete to authenticated using ((select auth.uid()) = user_id);

grant select on public.reward_claims, public.reward_ledger to authenticated;
create policy reward_claims_select_own on public.reward_claims
  for select to authenticated using ((select auth.uid()) = user_id);
create policy reward_ledger_select_own on public.reward_ledger
  for select to authenticated using ((select auth.uid()) = user_id);
revoke insert, update, delete on public.reward_claims, public.reward_ledger from anon, authenticated;

-- Membership state is written by trusted billing integrations, not by end users.
grant select on public.memberships to authenticated;
create policy memberships_select_own on public.memberships
  for select to authenticated using ((select auth.uid()) = user_id);

-- Notifications are created by trusted services; users may only read their own
-- and update the read marker (column-level grant prevents editing message data).
grant select on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;
create policy notifications_select_own on public.notifications
  for select to authenticated using ((select auth.uid()) = user_id);
create policy notifications_mark_read_own on public.notifications
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

grant select, insert, update, delete on public.saved_presets to authenticated;
create policy saved_presets_select_own on public.saved_presets
  for select to authenticated using ((select auth.uid()) = user_id);
create policy saved_presets_insert_own on public.saved_presets
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy saved_presets_update_own on public.saved_presets
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy saved_presets_delete_own on public.saved_presets
  for delete to authenticated using ((select auth.uid()) = user_id);

revoke all on function public.claim_daily_reward() from public, anon;
grant execute on function public.claim_daily_reward() to authenticated;
