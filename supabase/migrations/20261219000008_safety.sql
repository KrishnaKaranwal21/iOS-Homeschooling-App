-- Report and block (Apple guideline 1.2). Blocking already hides parents from each other in Community and Gather;
-- this also stops messages in a one-to-one chat between them, in both directions.
drop policy if exists "messages: send" on public.chat_messages;
create policy "messages: send" on public.chat_messages for insert to authenticated
  with check (
    sender_id = auth.uid()
    and public.is_chat_member(thread_id)
    and not exists (
      select 1 from public.chat_members m
      join public.chat_threads t on t.id = m.thread_id and not t.is_group
      where m.thread_id = chat_messages.thread_id
        and m.member_id <> auth.uid()
        and public.is_blocked_between(auth.uid(), m.member_id)
    )
  );

-- Reports go to the team (read them in the dashboard: Table Editor -> reports). Extra detail is optional.
alter table public.reports add column if not exists details text not null default ''
  check (char_length(details) <= 2000);
