-- Buat tabel chat_threads untuk menyimpan metadata percakapan
create table public.chat_threads (
  id uuid not null default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  title text null, -- Judul thread (auto-generate dari pesan pertama atau manual)
  created_at timestamp with time zone not null default now(),
  updated_at timestamp with time zone not null default now(),
  
  constraint chat_threads_pkey primary key (id),
  constraint chat_threads_user_id_fkey foreign key (user_id) references auth.users (id) on delete cascade
) tablespace pg_default;

-- Aktifkan RLS
alter table public.chat_threads enable row level security;

-- Policy: User hanya bisa lihat thread mereka sendiri
create policy "Users can view their own threads"
on public.chat_threads
for select
using (auth.uid() = user_id);

-- Policy: User bisa insert thread baru
create policy "Users can insert their own threads"
on public.chat_threads
for insert
with check (auth.uid() = user_id);

-- Policy: User bisa update thread mereka (misal: ubah title)
create policy "Users can update their own threads"
on public.chat_threads
for update
using (auth.uid() = user_id);

-- Policy: User bisa delete thread mereka
create policy "Users can delete their own threads"
on public.chat_threads
for delete
using (auth.uid() = user_id);

-- Tambahkan kolom thread_id ke chat_messages
alter table public.chat_messages 
add column thread_id uuid null;

-- Buat foreign key constraint
alter table public.chat_messages
add constraint chat_messages_thread_id_fkey 
foreign key (thread_id) references public.chat_threads (id) on delete cascade;

-- Buat index untuk performa query
create index chat_messages_thread_id_idx on public.chat_messages (thread_id);
create index chat_threads_user_id_updated_at_idx on public.chat_threads (user_id, updated_at desc);

-- Function untuk auto-update updated_at di chat_threads
create or replace function update_chat_thread_timestamp()
returns trigger as $$
begin
  update public.chat_threads
  set updated_at = now()
  where id = new.thread_id;
  return new;
end;
$$ language plpgsql;

-- Trigger untuk update timestamp saat ada pesan baru
create trigger update_thread_timestamp_on_message
after insert on public.chat_messages
for each row
when (new.thread_id is not null)
execute function update_chat_thread_timestamp();

