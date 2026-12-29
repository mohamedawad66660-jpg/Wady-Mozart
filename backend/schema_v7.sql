-- شغّل هذا الملف في Supabase > SQL Editor (بعد schema_v6.sql)

alter table public.payments add column if not exists provider text not null default 'fawry' check (provider in ('fawry','paymob'));
alter table public.payments alter column fawry_ref drop not null;
alter table public.payments add column if not exists checkout_url text;


-- باقات مخصصة قابلة للإضافة والتعطيل من المساعد الإداري (manage_plans)
alter table public.plans add column if not exists created_by uuid references public.profiles(id);
