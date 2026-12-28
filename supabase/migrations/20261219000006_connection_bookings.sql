-- Gatherings my connections have booked, so the app can say "Asha joined Clay & create".
-- Bookings stay private otherwise: only connected parents see each other's, and only which gathering.
create or replace function public.connection_bookings()
returns table (event_id uuid, parent_id uuid, parent_name text, booked_at timestamptz)
language sql stable security definer set search_path = public as $$
  select b.event_id, b.parent_id, p.display_name, b.created_at
  from public.event_bookings b
  join public.profiles p on p.id = b.parent_id
  join public.events e on e.id = b.event_id and not e.is_cancelled and e.ends_at > now()
  where b.parent_id <> auth.uid()
    and not public.is_blocked_between(auth.uid(), b.parent_id)
    and exists (
      select 1 from public.connections c
      where c.status = 'accepted'
        and ((c.requester_id = auth.uid() and c.addressee_id = b.parent_id)
          or (c.addressee_id = auth.uid() and c.requester_id = b.parent_id)))
  order by b.created_at desc
  limit 200
$$;
revoke all on function public.connection_bookings() from public, anon;
grant execute on function public.connection_bookings() to authenticated;
