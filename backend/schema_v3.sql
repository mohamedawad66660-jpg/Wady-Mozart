-- شغّل هذا الملف في Supabase > SQL Editor (بعد schema.sql و schema_v2.sql)

alter table public.profiles add column if not exists access_until timestamptz;

create table if not exists public.app_screens (
  id text primary key check (id ~ '^[a-z0-9_-]{1,30}$'),
  layout jsonb not null,
  updated_at timestamptz not null default now()
);
create table if not exists public.screen_history (
  id bigint generated always as identity primary key,
  screen text not null,
  layout jsonb not null,
  actor_id uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.access_codes (
  code text primary key,
  duration_days int,                 -- null = مدى الحياة
  max_uses int not null default 1,
  uses int not null default 0,
  active boolean not null default true,
  expires_at timestamptz,
  note text,
  created_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);
create table if not exists public.code_redemptions (
  code text not null references public.access_codes(code) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  redeemed_at timestamptz not null default now(),
  primary key (code, user_id)
);

alter table public.app_screens enable row level security;
alter table public.screen_history enable row level security;
alter table public.access_codes enable row level security;
alter table public.code_redemptions enable row level security;

-- استرداد الكود بشكل ذري (يمنع الاستخدام المزدوج)
create or replace function public.redeem_code(p_user uuid, p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare c public.access_codes%rowtype; base timestamptz; new_until timestamptz;
begin
  select * into c from access_codes where code = upper(trim(p_code)) for update;
  if not found or not c.active then return jsonb_build_object('ok', false, 'error', 'invalid_code'); end if;
  if c.expires_at is not null and c.expires_at < now() then return jsonb_build_object('ok', false, 'error', 'expired'); end if;
  if c.uses >= c.max_uses then return jsonb_build_object('ok', false, 'error', 'used_up'); end if;
  if exists (select 1 from code_redemptions where code = c.code and user_id = p_user) then
    return jsonb_build_object('ok', false, 'error', 'already_redeemed');
  end if;
  select greatest(coalesce(access_until, now()), now()) into base from profiles where id = p_user;
  new_until := case when c.duration_days is null then timestamptz '2099-12-31' else base + make_interval(days => c.duration_days) end;
  update profiles set access_until = new_until where id = p_user;
  update access_codes set uses = uses + 1 where code = c.code;
  insert into code_redemptions (code, user_id) values (c.code, p_user);
  return jsonb_build_object('ok', true, 'access_until', new_until);
end $$;
revoke execute on function public.redeem_code(uuid, text) from public, anon, authenticated;

insert into public.app_screens (id, layout) values ('home', $json$
{"type":"column","spacing":16,"padding":24,"children":[
{"type":"text","text":"أهلاً {{name}} 👋","size":26,"weight":"bold"},
{"type":"text","text":"{{role}}","size":14,"color":"secondary"},
{"type":"card","action":{"type":"navigate","screen":"voice"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"mic","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"تحدث مع معلمك الذكي","weight":"bold","size":18},{"type":"text","text":"محادثة صوتية مباشرة","size":13}]}]}]},
{"type":"card","action":{"type":"navigate","screen":"redeem"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"key","size":36,"color":"secondary"},{"type":"column","children":[{"type":"text","text":"عندك كود هدية؟","weight":"bold","size":18},{"type":"text","text":"أدخل الكود لتفعيل حسابك","size":13}]}]}]},
{"type":"card","visibleFor":["admin","super_admin"],"action":{"type":"navigate","screen":"admin"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"admin","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"المساعد الإداري","weight":"bold","size":18},{"type":"text","text":"غيّر التطبيق وأدر المستخدمين","size":13}]}]}]}
]}
$json$::jsonb) on conflict (id) do nothing;
