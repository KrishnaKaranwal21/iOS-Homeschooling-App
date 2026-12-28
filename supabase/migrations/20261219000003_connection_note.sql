-- A short introduction sent with a connection request ("We're also doing NIOS Level C…").
alter table public.connections
  add column if not exists note text not null default '' check (char_length(note) <= 300);
