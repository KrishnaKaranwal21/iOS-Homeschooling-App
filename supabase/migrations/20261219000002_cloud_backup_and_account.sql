-- Learnook: optional paid cloud backup of children's learning data, and account deletion.
-- Learning data stays on the phone unless the parent buys cloud backup (Apple In-App Purchase).
-- The purchase is verified on the server (an Edge Function using the App Store Server API, to be written)
-- and recorded in private.cloud_entitlements, which the app can never write itself.

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table private.cloud_entitlements (
  user_id uuid primary key references auth.users (id) on delete cascade,
  product_id text not null,
  original_transaction_id text not null unique,
  expires_at timestamptz not null,
  updated_at timestamptz not null default now()
);

-- True while the signed-in parent's cloud backup subscription is active.
create or replace function public.has_cloud_backup() returns boolean
language sql stable security definer set search_path = private, public as $$
  select exists (select 1 from private.cloud_entitlements
                 where user_id = auth.uid() and expires_at > now())
$$;
grant execute on function public.has_cloud_backup() to authenticated;

-- The app's own records, stored as JSON as the app saves them, so the phone stays the source of truth and a
-- restore is a straight copy back. Child names never go to any model; these rows are for the family alone.
create table public.cloud_children (
  id uuid primary key,                       -- the app's Child.id
  owner_id uuid not null references auth.users (id) on delete cascade,
  record jsonb not null,
  updated_at timestamptz not null default now()
);
create index cloud_children_owner on public.cloud_children (owner_id);

create table public.cloud_week_plans (
  child_id uuid not null references public.cloud_children (id) on delete cascade,
  owner_id uuid not null references auth.users (id) on delete cascade,
  week_start date not null,
  record jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (child_id, week_start)
);

-- Append-only learning log; ids come from the app, so uploading twice is harmless.
create table public.cloud_learning_events (
  id uuid primary key,                       -- the app's LearningEvent id
  child_id uuid not null references public.cloud_children (id) on delete cascade,
  owner_id uuid not null references auth.users (id) on delete cascade,
  occurred_at timestamptz not null,
  record jsonb not null
);
create index cloud_learning_events_child on public.cloud_learning_events (child_id, occurred_at);

create trigger cloud_children_touch before update on public.cloud_children
  for each row execute function public.touch_updated_at();
create trigger cloud_week_plans_touch before update on public.cloud_week_plans
  for each row execute function public.touch_updated_at();

alter table public.cloud_children enable row level security;
alter table public.cloud_week_plans enable row level security;
alter table public.cloud_learning_events enable row level security;

-- Reading back (restore) is always allowed for the owner, even after the subscription ends, so a family never
-- loses access to their own copy. Writing needs an active subscription.
create policy "cloud children: read own" on public.cloud_children for select to authenticated
  using (owner_id = auth.uid());
create policy "cloud children: write while subscribed" on public.cloud_children for insert to authenticated
  with check (owner_id = auth.uid() and public.has_cloud_backup());
create policy "cloud children: update while subscribed" on public.cloud_children for update to authenticated
  using (owner_id = auth.uid() and public.has_cloud_backup()) with check (owner_id = auth.uid());
create policy "cloud children: delete own" on public.cloud_children for delete to authenticated
  using (owner_id = auth.uid());

create policy "cloud plans: read own" on public.cloud_week_plans for select to authenticated
  using (owner_id = auth.uid());
create policy "cloud plans: write while subscribed" on public.cloud_week_plans for insert to authenticated
  with check (owner_id = auth.uid() and public.has_cloud_backup());
create policy "cloud plans: update while subscribed" on public.cloud_week_plans for update to authenticated
  using (owner_id = auth.uid() and public.has_cloud_backup()) with check (owner_id = auth.uid());
create policy "cloud plans: delete own" on public.cloud_week_plans for delete to authenticated
  using (owner_id = auth.uid());

create policy "cloud events: read own" on public.cloud_learning_events for select to authenticated
  using (owner_id = auth.uid());
create policy "cloud events: add while subscribed" on public.cloud_learning_events for insert to authenticated
  with check (owner_id = auth.uid() and public.has_cloud_backup());
create policy "cloud events: delete own" on public.cloud_learning_events for delete to authenticated
  using (owner_id = auth.uid());

-- Apple requires deleting an account from inside the app. Removes the sign-in and, through the foreign keys,
-- the profile, social rows and any cloud backup.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  delete from auth.users where id = auth.uid();
end $$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;
