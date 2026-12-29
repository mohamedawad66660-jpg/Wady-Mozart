-- شغّل هذا الملف في Supabase > SQL Editor (بعد schema.sql)
create table if not exists public.admin_audit (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id) on delete set null,
  tool text not null,
  args jsonb,
  ok boolean not null,
  created_at timestamptz not null default now()
);
alter table public.admin_audit enable row level security;
