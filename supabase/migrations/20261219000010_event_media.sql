-- Gathering pictures for every parent: the host's cover photo, and the photo gallery that the host and booked
-- families add to. Files live in the private bucket "event-media" as "<event id>/cover.jpg" and
-- "<event id>/photos/<photo id>.jpg". Any signed-in parent can see them (like the gatherings themselves).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('event-media', 'event-media', false, 10485760, array['image/jpeg'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- The gathering a file belongs to (its first folder), or null for a badly named file.
create or replace function public.event_of_media(path text) returns uuid
language plpgsql immutable as $$
begin
  return (storage.foldername(path))[1]::uuid;
exception when others then
  return null;
end $$;

-- True when the signed-in parent hosts this gathering or has a place at it.
create or replace function public.takes_part_in(e uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select public.hosts_event(e)
      or exists (select 1 from public.event_bookings where event_id = e and parent_id = auth.uid())
$$;

drop policy if exists "event media: read" on storage.objects;
create policy "event media: read" on storage.objects for select to authenticated
  using (bucket_id = 'event-media');

drop policy if exists "event media: add" on storage.objects;
create policy "event media: add" on storage.objects for insert to authenticated
  with check (
    bucket_id = 'event-media'
    and case when name like '%/cover.jpg' then public.hosts_event(public.event_of_media(name))
             else public.takes_part_in(public.event_of_media(name)) end
  );

-- Replacing the cover (upsert) is an update.
drop policy if exists "event media: replace cover" on storage.objects;
create policy "event media: replace cover" on storage.objects for update to authenticated
  using (bucket_id = 'event-media' and name like '%/cover.jpg' and public.hosts_event(public.event_of_media(name)));

create table if not exists public.event_photos (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events (id) on delete cascade,
  uploader_id uuid not null references public.profiles (id) on delete cascade,
  path text not null check (char_length(path) <= 200),
  created_at timestamptz not null default now()
);
create index if not exists event_photos_event on public.event_photos (event_id, created_at);
alter table public.event_photos enable row level security;

drop policy if exists "event photos: read" on public.event_photos;
create policy "event photos: read" on public.event_photos for select to authenticated
  using (not public.is_blocked_between(auth.uid(), uploader_id));
drop policy if exists "event photos: add" on public.event_photos;
create policy "event photos: add" on public.event_photos for insert to authenticated
  with check (uploader_id = auth.uid() and public.takes_part_in(event_id));
drop policy if exists "event photos: remove own" on public.event_photos;
create policy "event photos: remove own" on public.event_photos for delete to authenticated
  using (uploader_id = auth.uid() or public.hosts_event(event_id));

-- New gallery photos reach open apps live.
do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'event_photos') then
    alter publication supabase_realtime add table public.event_photos;
  end if;
end $$;
