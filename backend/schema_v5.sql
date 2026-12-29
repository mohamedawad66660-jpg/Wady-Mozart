-- شغّل هذا الملف في Supabase > SQL Editor (بعد schema_v4.sql)

alter table public.profiles add column if not exists location_consent_at timestamptz;

-- جدول الطالب ومكان مذاكرته (يضبطه الطالب بنفسه)
create table if not exists public.study_plans (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  windows jsonb not null default '[]'::jsonb,   -- [{day:1-7 (1=الاثنين), start:"16:00", end:"18:00"}]
  place_lat double precision,
  place_lng double precision,
  place_radius_m int not null default 150 check (place_radius_m between 50 and 1000),
  place_label text,
  updated_at timestamptz not null default now()
);

-- فحوصات التواجد: لا تُخزَّن إحداثيات الطالب، فقط هل هو في المكان وتقريب المسافة
create table if not exists public.presence_checks (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  at timestamptz not null default now(),
  at_place boolean not null,
  distance_m int not null,
  accuracy_m int not null,
  in_window boolean not null default true
);
create index if not exists presence_checks_user_idx on public.presence_checks (user_id, at desc);

alter table public.study_plans enable row level security;
alter table public.presence_checks enable row level security;

-- حذف الفحوصات الأقدم من 90 يوماً (فعّله من Database > Cron أو شغّله دورياً)
create or replace function public.purge_old_presence() returns void
language sql security definer set search_path = public as $$
  delete from presence_checks where at < now() - interval '90 days';
$$;
revoke execute on function public.purge_old_presence() from public, anon, authenticated;

-- بطاقة «جدول المذاكرة» في الشاشة الرئيسية (مرة واحدة)
update public.app_screens
set layout = jsonb_set(layout, '{children}', (layout->'children') || $j$[
{"type":"card","action":{"type":"navigate","screen":"plan"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"book","size":36,"color":"secondary"},{"type":"column","children":[{"type":"text","text":"جدول المذاكرة","weight":"bold","size":18},{"type":"text","text":"أيامك وأوقاتك ومكان مذاكرتك","size":13}]}]}]}
]$j$::jsonb),
    updated_at = now()
where id = 'home'
  and jsonb_typeof(layout->'children') = 'array'
  and layout::text not like '%"plan"%';
