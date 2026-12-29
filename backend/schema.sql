-- شغّل هذا الملف كاملاً في Supabase > SQL Editor

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  full_name text,
  role text not null default 'student' check (role in ('student','admin','super_admin')),
  created_at timestamptz not null default now()
);

create table if not exists public.app_config (
  key text primary key,
  value jsonb not null,
  updated_at timestamptz not null default now()
);

insert into public.app_config (key, value) values
  ('theme', '{"primary":"#4F46E5","secondary":"#06B6D4","background":"#0F172A","surface":"#1E293B","text":"#F8FAFC","backgroundImageUrl":null,"darkMode":true}')
on conflict (key) do nothing;

-- إنشاء profile تلقائياً عند تسجيل مستخدم جديد
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, full_name)
  values (new.id, new.email, coalesce(new.raw_user_meta_data->>'full_name',''));
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- الأمان: كل شيء مغلق افتراضياً. الـ Backend يستخدم service role فيتجاوز RLS.
alter table public.profiles enable row level security;
alter table public.app_config enable row level security;

create policy "own profile read" on public.profiles
  for select using (auth.uid() = id);
create policy "theme is public" on public.app_config
  for select using (key = 'theme');
