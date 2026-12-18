-- One chat per pair of connected parents, found or created on the server so both phones use the same one.
create or replace function public.start_direct_chat(other uuid) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  me uuid := auth.uid();
  t uuid;
begin
  if me is null or other is null or other = me then
    raise exception 'Invalid chat';
  end if;
  if public.is_blocked_between(me, other) then
    raise exception 'Blocked';
  end if;
  if not exists (
    select 1 from public.connections
    where status = 'accepted'
      and ((requester_id = me and addressee_id = other) or (requester_id = other and addressee_id = me))
  ) then
    raise exception 'Not connected';
  end if;

  select m1.thread_id into t
  from public.chat_members m1
  join public.chat_members m2 on m2.thread_id = m1.thread_id and m2.member_id = other
  join public.chat_threads th on th.id = m1.thread_id and not th.is_group
  where m1.member_id = me
  limit 1;

  if t is null then
    insert into public.chat_threads (created_by, is_group) values (me, false) returning id into t;
    insert into public.chat_members (thread_id, member_id) values (t, me), (t, other);
  end if;
  return t;
end $$;
revoke all on function public.start_direct_chat(uuid) from public, anon;
grant execute on function public.start_direct_chat(uuid) to authenticated;

-- Connected parents can always see each other's name and profile, even if one hides from Community search.
create policy "profiles: read connections" on public.profiles for select to authenticated
  using (exists (
    select 1 from public.connections c
    where c.status = 'accepted'
      and ((c.requester_id = auth.uid() and c.addressee_id = profiles.id)
        or (c.addressee_id = auth.uid() and c.requester_id = profiles.id))
  ));
