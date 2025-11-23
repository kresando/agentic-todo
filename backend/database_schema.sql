-- Enable Vector Extension for AI Memory
create extension if not exists vector;

-- 1. TASKS TABLE
create table if not exists public.tasks (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  title text not null,
  description text,
  is_completed boolean default false,
  due_date timestamptz,
  priority text check (priority in ('low', 'medium', 'high')),
  tags text[], 
  parent_id uuid references public.tasks(id), -- Untuk subtasks
  created_at timestamptz default now(),
  updated_at timestamptz default now()
);

-- 2. MEMORIES TABLE (For Long Term Memory / RAG)
create table if not exists public.memories (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  content text not null,
  embedding vector(1536), -- Sesuai ukuran OpenAI embedding (text-embedding-3-small)
  metadata jsonb default '{}'::jsonb,
  created_at timestamptz default now()
);

-- Indexing for Vector Search (IVFFlat atau HNSW)
create index on public.memories using ivfflat (embedding vector_cosine_ops)
with (lists = 100);

-- 3. LANGGRAPH CHECKPOINTS (Persistence)
-- LangGraph biasanya butuh penyimpanan state blobs. 
-- Kita buat tabel generik untuk menyimpan checkpoint graph.
create table if not exists public.checkpoints (
  thread_id text not null,
  checkpoint_id text not null,
  parent_id text,
  checkpoint bytea,
  metadata jsonb default '{}'::jsonb,
  created_at timestamptz default now(),
  primary key (thread_id, checkpoint_id)
);

-- 4. ROW LEVEL SECURITY (RLS) POLICIES
alter table public.tasks enable row level security;
alter table public.memories enable row level security;
alter table public.checkpoints enable row level security;

-- Policy: Users can only see their own tasks
create policy "Users can view their own tasks"
on public.tasks for select
using (auth.uid() = user_id);

create policy "Users can insert their own tasks"
on public.tasks for insert
with check (auth.uid() = user_id);

create policy "Users can update their own tasks"
on public.tasks for update
using (auth.uid() = user_id);

create policy "Users can delete their own tasks"
on public.tasks for delete
using (auth.uid() = user_id);

-- Policy for Memories
create policy "Users can view their own memories"
on public.memories for select
using (auth.uid() = user_id);

create policy "Users can insert their own memories"
on public.memories for insert
with check (auth.uid() = user_id);

