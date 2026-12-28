-- Learnook: sign-in profiles and the social features (Community, Gather, Chats).
-- Every table has Row Level Security on: nothing is readable until a policy below allows it.
-- Children's learning data is NOT here; it stays on the phone unless the family buys cloud backup (next file).

create extension if not exists "pgcrypto";

-- Keeps updated_at current.
create or replace function public.touch_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end $$;

-- ---------------------------------------------------------------------------
-- Profiles
-- ---------------------------------------------------------------------------

-- What other parents can see. One row per signed-in parent, created at sign-up.
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 80),
  bio text not null default '' check (char_length(bio) <= 1000),
  looking_for text[] not null default '{}',
  interests text[] not null default '{}',
  -- Only the area is ever shown, never an exact address or distance.
  place text not null default '' check (char_length(place) <= 80),
  city text not null default '' check (char_length(city) <= 80),
  country text not null default 'India' check (char_length(country) <= 80),
  -- Off: hidden from Community search and suggestions.
  is_discoverable boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger profiles_touch before update on public.profiles
  for each row execute function public.touch_updated_at();

-- Contact details only the parent can see.
create table public.profile_private (
  id uuid primary key references public.profiles (id) on delete cascade,
  email text not null default '',
  mobile text not null default '' check (char_length(mobile) <= 20),
  updated_at timestamptz not null default now()
);
create trigger profile_private_touch before update on public.profile_private
  for each row execute function public.touch_updated_at();

-- What a parent chooses to share about each child on their profile ("Mum to Arya, 13").
-- No learning data, plans or progress here.
create table public.profile_children (
  id uuid primary key default gen_random_uuid(),
  parent_id uuid not null references public.profiles (id) on delete cascade,
  first_name text not null check (char_length(first_name) between 1 and 40),
  age smallint check (age between 0 and 25),
  level text not null default '',
  interests text[] not null default '{}',
  created_at timestamptz not null default now()
);
create index profile_children_parent on public.profile_children (parent_id);

-- New sign-ups get their rows straight away.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id) values (new.id) on conflict do nothing;
  insert into public.profile_private (id, email) values (new.id, coalesce(new.email, '')) on conflict do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Blocks and reports (Apple requires report and block for user content)
-- ---------------------------------------------------------------------------

create table public.blocks (
  blocker_id uuid not null references public.profiles (id) on delete cascade,
  blocked_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  check (blocker_id <> blocked_id)
);

-- True when either parent blocked the other.
create or replace function public.is_blocked_between(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.blocks
    where (blocker_id = a and blocked_id = b) or (blocker_id = b and blocked_id = a)
  )
$$;

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles (id) on delete cascade,
  target_type text not null check (target_type in ('profile', 'event', 'message', 'question')),
  target_id uuid not null,
  reason text not null check (char_length(reason) between 1 and 1000),
  status text not null default 'open' check (status in ('open', 'reviewed', 'actioned')),
  created_at timestamptz not null default now()
);

-- ---------------------------------------------------------------------------
-- Connections between parents
-- ---------------------------------------------------------------------------

create table public.connections (
  requester_id uuid not null references public.profiles (id) on delete cascade,
  addressee_id uuid not null references public.profiles (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (requester_id, addressee_id),
  check (requester_id <> addressee_id)
);
create trigger connections_touch before update on public.connections
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------------
-- Gatherings (events), bookings and questions
-- ---------------------------------------------------------------------------

create table public.events (
  id uuid primary key default gen_random_uuid(),
  host_id uuid not null references public.profiles (id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  category text not null default '',
  kind text not null default 'gathering',
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  mode text not null default 'inPerson' check (mode in ('inPerson', 'online')),
  locality text not null default '',
  location text not null default '',
  country text not null default 'India',
  latitude double precision,
  longitude double precision,
  ages text not null default '',
  parent_presence text not null default 'required',
  about text not null default '' check (char_length(about) <= 4000),
  faqs jsonb not null default '[]',
  -- Rupees per place; null = free. Payment itself is not handled here yet.
  price integer check (price is null or price >= 0),
  capacity integer check (capacity is null or capacity > 0),
  symbol text not null default 'calendar',
  cover_path text,
  is_cancelled boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index events_starts on public.events (starts_at);
create trigger events_touch before update on public.events
  for each row execute function public.touch_updated_at();

create table public.event_bookings (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  parent_id uuid not null references public.profiles (id) on delete cascade,
  -- Contact details for the host: parent name, email, mobile, child names, notes.
  registrant jsonb not null default '{}',
  places smallint not null default 1 check (places between 1 and 10),
  accompanying boolean not null default true,
  amount_paid integer,
  created_at timestamptz not null default now(),
  unique (event_id, parent_id)
);
create index event_bookings_parent on public.event_bookings (parent_id);

create table public.event_questions (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  asker_id uuid not null references public.profiles (id) on delete cascade,
  question text not null check (char_length(question) between 1 and 1000),
  answer text check (answer is null or char_length(answer) <= 2000),
  answered_at timestamptz,
  created_at timestamptz not null default now()
);
create index event_questions_event on public.event_questions (event_id);

-- True when the signed-in parent hosts the event.
create or replace function public.hosts_event(e uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.events where id = e and host_id = auth.uid())
$$;

-- ---------------------------------------------------------------------------
-- Chats
-- ---------------------------------------------------------------------------

create table public.chat_threads (
  id uuid primary key default gen_random_uuid(),
  title text not null default '' check (char_length(title) <= 80),
  is_group boolean not null default false,
  created_by uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  last_message_at timestamptz not null default now()
);

create table public.chat_members (
  thread_id uuid not null references public.chat_threads (id) on delete cascade,
  member_id uuid not null references public.profiles (id) on delete cascade,
  is_admin boolean not null default false,
  -- Each member's own settings.
  is_muted boolean not null default false,
  is_pinned boolean not null default false,
  last_read_at timestamptz not null default now(),
  joined_at timestamptz not null default now(),
  primary key (thread_id, member_id)
);
create index chat_members_member on public.chat_members (member_id);

create table public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  thread_id uuid not null references public.chat_threads (id) on delete cascade,
  sender_id uuid not null references public.profiles (id) on delete cascade,
  body text not null default '' check (char_length(body) <= 4000),
  kind text not null default 'text' check (kind in ('text', 'photo', 'voice')),
  media_path text,
  created_at timestamptz not null default now()
);
create index chat_messages_thread on public.chat_messages (thread_id, created_at);

-- True when the signed-in parent is in the chat.
create or replace function public.is_chat_member(t uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.chat_members where thread_id = t and member_id = auth.uid())
$$;

-- A new message moves its chat to the top.
create or replace function public.bump_thread() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  update public.chat_threads set last_message_at = new.created_at where id = new.thread_id;
  return new;
end $$;
create trigger chat_messages_bump after insert on public.chat_messages
  for each row execute function public.bump_thread();

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.profile_private enable row level security;
alter table public.profile_children enable row level security;
alter table public.blocks enable row level security;
alter table public.reports enable row level security;
alter table public.connections enable row level security;
alter table public.events enable row level security;
alter table public.event_bookings enable row level security;
alter table public.event_questions enable row level security;
alter table public.chat_threads enable row level security;
alter table public.chat_members enable row level security;
alter table public.chat_messages enable row level security;

-- Profiles: signed-in parents see discoverable, unblocked profiles and always their own.
create policy "profiles: read" on public.profiles for select to authenticated
  using (id = auth.uid() or (is_discoverable and not public.is_blocked_between(id, auth.uid())));
create policy "profiles: update own" on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

create policy "profile_private: own" on public.profile_private for all to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

create policy "profile_children: read" on public.profile_children for select to authenticated
  using (exists (select 1 from public.profiles p where p.id = parent_id));  -- follows the profile's visibility
create policy "profile_children: write own" on public.profile_children for all to authenticated
  using (parent_id = auth.uid()) with check (parent_id = auth.uid());

create policy "blocks: own" on public.blocks for all to authenticated
  using (blocker_id = auth.uid()) with check (blocker_id = auth.uid());

-- Reports can be filed but not read back from the app; the team reviews them in the dashboard.
create policy "reports: file" on public.reports for insert to authenticated
  with check (reporter_id = auth.uid());

create policy "connections: read own" on public.connections for select to authenticated
  using (auth.uid() in (requester_id, addressee_id));
create policy "connections: request" on public.connections for insert to authenticated
  with check (requester_id = auth.uid() and status = 'pending'
              and not public.is_blocked_between(requester_id, addressee_id));
create policy "connections: answer" on public.connections for update to authenticated
  using (addressee_id = auth.uid()) with check (addressee_id = auth.uid());
create policy "connections: remove" on public.connections for delete to authenticated
  using (auth.uid() in (requester_id, addressee_id));

-- Events: every signed-in parent can browse; hosts manage their own.
create policy "events: read" on public.events for select to authenticated
  using (not public.is_blocked_between(host_id, auth.uid()));
create policy "events: host writes" on public.events for all to authenticated
  using (host_id = auth.uid()) with check (host_id = auth.uid());

-- Bookings: the parent's own, and the host sees bookings for their events.
create policy "bookings: read" on public.event_bookings for select to authenticated
  using (parent_id = auth.uid() or public.hosts_event(event_id));
create policy "bookings: book" on public.event_bookings for insert to authenticated
  with check (parent_id = auth.uid());
create policy "bookings: cancel" on public.event_bookings for delete to authenticated
  using (parent_id = auth.uid());

-- Questions: anyone can read questions on an event; the host answers.
create policy "questions: read" on public.event_questions for select to authenticated using (true);
create policy "questions: ask" on public.event_questions for insert to authenticated
  with check (asker_id = auth.uid() and answer is null);
create policy "questions: host answers" on public.event_questions for update to authenticated
  using (public.hosts_event(event_id)) with check (public.hosts_event(event_id));
create policy "questions: remove own" on public.event_questions for delete to authenticated
  using (asker_id = auth.uid() or public.hosts_event(event_id));

-- Chats: only members see a chat, its members and its messages.
create policy "threads: read" on public.chat_threads for select to authenticated
  using (public.is_chat_member(id));
create policy "threads: create" on public.chat_threads for insert to authenticated
  with check (created_by = auth.uid());
create policy "threads: rename" on public.chat_threads for update to authenticated
  using (public.is_chat_member(id)) with check (public.is_chat_member(id));

create policy "members: read" on public.chat_members for select to authenticated
  using (public.is_chat_member(thread_id));
-- The creator adds people (themselves first); admins add more later.
create policy "members: add" on public.chat_members for insert to authenticated
  with check (
    exists (select 1 from public.chat_threads t where t.id = thread_id and t.created_by = auth.uid())
    or exists (select 1 from public.chat_members m where m.thread_id = chat_members.thread_id
               and m.member_id = auth.uid() and m.is_admin)
  );
create policy "members: own settings" on public.chat_members for update to authenticated
  using (member_id = auth.uid()) with check (member_id = auth.uid());
create policy "members: leave" on public.chat_members for delete to authenticated
  using (member_id = auth.uid());

create policy "messages: read" on public.chat_messages for select to authenticated
  using (public.is_chat_member(thread_id));
create policy "messages: send" on public.chat_messages for insert to authenticated
  with check (sender_id = auth.uid() and public.is_chat_member(thread_id));
create policy "messages: delete own" on public.chat_messages for delete to authenticated
  using (sender_id = auth.uid());

-- Live chat updates.
alter publication supabase_realtime add table public.chat_messages;
