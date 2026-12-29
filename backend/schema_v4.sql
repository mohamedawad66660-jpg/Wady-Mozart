-- شغّل هذا الملف في Supabase > SQL Editor (بعد schema_v3.sql)

alter table public.profiles add column if not exists camera_consent_at timestamptz;

create table if not exists public.study_sessions (
  id bigint generated always as identity primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  planned_minutes int not null,
  actual_seconds int not null,
  focus_percent int not null,
  away_count int not null default 0,        -- عدد مرات فقدان التركيز (20 ثانية فأكثر)
  left_app_count int not null default 0,    -- عدد مرات مغادرة التطبيق
  left_app_seconds int not null default 0,
  ended_early boolean not null default false,
  start_check text check (start_check in ('good','weak','none')),
  mid_check text check (mid_check in ('good','weak','none')),
  created_at timestamptz not null default now()
);
create index if not exists study_sessions_user_idx on public.study_sessions (user_id, created_at desc);
alter table public.study_sessions enable row level security;

-- إضافة بطاقة «وضع المذاكرة» للشاشة الرئيسية الحالية (مرة واحدة فقط)
update public.app_screens
set layout = jsonb_set(layout, '{children}', (layout->'children') || $j$[
{"type":"card","action":{"type":"navigate","screen":"study"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"timer","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"وضع المذاكرة","weight":"bold","size":18},{"type":"text","text":"جلسة مذاكرة مع قياس التركيز","size":13}]}]}]}
]$j$::jsonb),
    updated_at = now()
where id = 'home'
  and jsonb_typeof(layout->'children') = 'array'
  and layout::text not like '%"study"%';
