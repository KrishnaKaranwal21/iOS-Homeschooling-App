-- Photos and voice messages in chats, kept in a private Storage bucket. Files are stored as
-- "<chat id>/<message id>.jpg|m4a", and only members of that chat can upload or open them.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-media', 'chat-media', false, 10485760, array['image/jpeg', 'audio/mp4'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- The chat a file belongs to (its first folder), or null for a badly named file.
create or replace function public.chat_of_media(path text) returns uuid
language plpgsql immutable as $$
begin
  return (storage.foldername(path))[1]::uuid;
exception when others then
  return null;
end $$;

drop policy if exists "chat media: members read" on storage.objects;
create policy "chat media: members read" on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and public.is_chat_member(public.chat_of_media(name)));

drop policy if exists "chat media: members upload" on storage.objects;
create policy "chat media: members upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-media' and public.is_chat_member(public.chat_of_media(name)));

-- How long a voice message is, so the player shows it before downloading.
alter table public.chat_messages add column if not exists media_seconds real;
