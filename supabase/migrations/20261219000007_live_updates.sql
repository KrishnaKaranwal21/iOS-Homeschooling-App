-- Live updates for Gather and Community. Realtime only sends rows a parent may read (Row Level Security), so:
--  * connections: each parent hears about requests to or from them;
--  * event_questions: questions and answers on gatherings;
--  * events: any change, including a new booking, because each booking updates the gathering's place count.
-- Bookings themselves stay private and are not broadcast.
alter table public.events add column if not exists booked_places integer not null default 0;

create or replace function public.update_booked_places() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  e uuid := coalesce(new.event_id, old.event_id);
begin
  update public.events
     set booked_places = coalesce((select sum(places) from public.event_bookings where event_id = e), 0)
   where id = e;
  return null;
end $$;

drop trigger if exists event_bookings_count on public.event_bookings;
create trigger event_bookings_count after insert or update or delete on public.event_bookings
  for each row execute function public.update_booked_places();

-- Fill the count for bookings made before this update.
update public.events e
   set booked_places = coalesce((select sum(places) from public.event_bookings b where b.event_id = e.id), 0);

do $$
begin
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'events') then
    alter publication supabase_realtime add table public.events;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'event_questions') then
    alter publication supabase_realtime add table public.event_questions;
  end if;
  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and tablename = 'connections') then
    alter publication supabase_realtime add table public.connections;
  end if;
end $$;
