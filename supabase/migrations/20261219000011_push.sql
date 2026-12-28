-- Push notifications. Each phone saves its Apple push token here; database triggers send each new message,
-- connection request or answer, booking and question to the "push" Edge Function, which sends it through Apple.
-- Nothing is sent until the function's address and secret are saved in Vault (see supabase/README.md).
create extension if not exists pg_net;

create table if not exists public.device_tokens (
  token text primary key check (char_length(token) between 32 and 200),
  parent_id uuid not null references public.profiles (id) on delete cascade,
  environment text not null default 'production' check (environment in ('development', 'production')),
  updated_at timestamptz not null default now()
);
create index if not exists device_tokens_parent on public.device_tokens (parent_id);
alter table public.device_tokens enable row level security;
drop policy if exists "device tokens: own" on public.device_tokens;
create policy "device tokens: own" on public.device_tokens for all to authenticated
  using (parent_id = auth.uid()) with check (parent_id = auth.uid());

-- Saves this phone's token for the signed-in parent (a phone that changed hands moves to the new parent).
create or replace function public.save_device_token(token text, environment text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  insert into public.device_tokens (token, parent_id, environment, updated_at)
  values (save_device_token.token, auth.uid(), save_device_token.environment, now())
  on conflict (token) do update set parent_id = auth.uid(), environment = excluded.environment, updated_at = now();
end $$;
revoke all on function public.save_device_token(text, text) from public, anon;
grant execute on function public.save_device_token(text, text) to authenticated;

-- Sends the change to the push function, if it has been set up.
create or replace function private.send_to_push() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  url text;
  secret text;
begin
  select decrypted_secret into url from vault.decrypted_secrets where name = 'push_function_url';
  select decrypted_secret into secret from vault.decrypted_secrets where name = 'push_webhook_secret';
  if url is null or secret is null then return null; end if;
  perform net.http_post(
    url := url,
    body := jsonb_build_object('table', tg_table_name, 'type', tg_op, 'record', to_jsonb(new),
                               'old_record', case when tg_op = 'UPDATE' then to_jsonb(old) end),
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-push-secret', secret)
  );
  return null;
end $$;

drop trigger if exists push_messages on public.chat_messages;
create trigger push_messages after insert on public.chat_messages
  for each row execute function private.send_to_push();
drop trigger if exists push_connections on public.connections;
create trigger push_connections after insert or update of status on public.connections
  for each row execute function private.send_to_push();
drop trigger if exists push_bookings on public.event_bookings;
create trigger push_bookings after insert on public.event_bookings
  for each row execute function private.send_to_push();
drop trigger if exists push_questions on public.event_questions;
create trigger push_questions after insert or update of answer on public.event_questions
  for each row execute function private.send_to_push();
