-- Buat tabel chat_messages
create table public.chat_messages (
  id uuid not null default gen_random_uuid (),
  user_id uuid not null default auth.uid (),
  role text not null check (role in ('user', 'ai', 'system')),
  content text null, -- Bisa null jika custom message tanpa teks
  type text not null default 'text', -- 'text', 'custom' (untuk typing/proposal)
  metadata jsonb null default '{}'::jsonb, -- Untuk menyimpan extracted_tasks, isSaved, dll
  created_at timestamp with time zone not null default now(),
  
  constraint chat_messages_pkey primary key (id),
  constraint chat_messages_user_id_fkey foreign KEY (user_id) references auth.users (id) on delete cascade
) tablespace pg_default;

-- Aktifkan RLS (Row Level Security)
alter table public.chat_messages enable row level security;

-- Policy: User hanya bisa melihat pesan mereka sendiri
create policy "Users can view their own chat messages"
on public.chat_messages
for select
using (auth.uid() = user_id);

-- Policy: User bisa insert pesan mereka sendiri (termasuk pesan AI yang digenerate di client-side sementara)
create policy "Users can insert their own chat messages"
on public.chat_messages
for insert
with check (auth.uid() = user_id);

-- Policy: User bisa update metadata (misal status isSaved)
create policy "Users can update their own chat messages"
on public.chat_messages
for update
using (auth.uid() = user_id);

