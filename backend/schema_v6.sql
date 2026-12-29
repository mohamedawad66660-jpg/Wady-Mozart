-- شغّل هذا الملف في Supabase > SQL Editor (بعد schema_v5.sql)
-- الشحن عبر فوري: الباقات والمدفوعات

create table if not exists public.plans (
  id text primary key,
  name text not null,
  days int not null check (days > 0),
  price_egp numeric(10,2) not null check (price_egp > 0),
  active boolean not null default true,
  sort int not null default 0
);
-- ⚠️ أسعار تجريبية: عدّلها قبل الإطلاق (update public.plans set price_egp = ... where id = ...)
insert into public.plans (id, name, days, price_egp, sort) values
  ('month',  'شهر',        30, 100.00, 1),
  ('term',   'ترم (4 شهور)', 120, 300.00, 2),
  ('year',   'سنة',        365, 800.00, 3)
on conflict (id) do nothing;

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  merchant_ref text not null unique,
  user_id uuid not null references public.profiles(id) on delete cascade,
  plan_id text not null references public.plans(id),
  days int not null,
  amount numeric(10,2) not null,
  status text not null default 'pending' check (status in ('pending','paid','expired','failed')),
  fawry_ref text,
  expires_at timestamptz,
  created_at timestamptz not null default now(),
  paid_at timestamptz
);
create index if not exists payments_user_idx on public.payments (user_id, created_at desc);
alter table public.plans enable row level security;
alter table public.payments enable row level security;

-- تنفيذ الدفع بشكل ذري ومرة واحدة فقط (يمنع التفعيل المزدوج لو وصل الإشعار مرتين)
create or replace function public.fulfill_payment(p_ref text, p_paid numeric) returns jsonb
language plpgsql security definer set search_path = public as $$
declare p public.payments%rowtype; base timestamptz; new_until timestamptz;
begin
  select * into p from payments where merchant_ref = p_ref for update;
  if not found then return jsonb_build_object('ok', false, 'error', 'not_found'); end if;
  if p.status = 'paid' then return jsonb_build_object('ok', true, 'already', true); end if;
  if p_paid < p.amount then return jsonb_build_object('ok', false, 'error', 'amount_mismatch'); end if;
  select greatest(coalesce(access_until, now()), now()) into base from profiles where id = p.user_id;
  new_until := base + make_interval(days => p.days);
  update profiles set access_until = new_until where id = p.user_id;
  update payments set status = 'paid', paid_at = now() where id = p.id;
  return jsonb_build_object('ok', true, 'access_until', new_until);
end $$;
revoke execute on function public.fulfill_payment(text, numeric) from public, anon, authenticated;

-- بطاقة «شحن الحساب» في الشاشة الرئيسية (مرة واحدة)
update public.app_screens
set layout = jsonb_set(layout, '{children}', (layout->'children') || $j$[
{"type":"card","action":{"type":"navigate","screen":"shop"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"key","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"شحن الحساب","weight":"bold","size":18},{"type":"text","text":"اشحن من فوري وفعّل المعلم الذكي","size":13}]}]}]}
]$j$::jsonb),
    updated_at = now()
where id = 'home'
  and jsonb_typeof(layout->'children') = 'array'
  and layout::text not like '%"shop"%';
