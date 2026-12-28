-- Gather details the app shows without reading other parents' profiles.
alter table public.events
  add column if not exists host_name text not null default '' check (char_length(host_name) <= 80),
  add column if not exists host_role text not null default 'Parent host' check (char_length(host_role) <= 40),
  -- One of the app's built-in cover pictures; uploaded photos come later (Storage).
  add column if not exists cover_name text;

alter table public.event_questions
  add column if not exists asker_name text not null default '' check (char_length(asker_name) <= 80);

-- How many places are booked on each event, without showing who booked (bookings stay private).
create or replace function public.event_booking_counts(ids uuid[])
returns table (event_id uuid, places bigint)
language sql stable security definer set search_path = public as $$
  select b.event_id, sum(b.places)::bigint from public.event_bookings b
  where b.event_id = any(ids) group by b.event_id
$$;
revoke all on function public.event_booking_counts(uuid[]) from public, anon;
grant execute on function public.event_booking_counts(uuid[]) to authenticated;
