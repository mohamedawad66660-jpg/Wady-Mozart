import crypto from 'node:crypto';
import { validateLayout } from './layout.js';
// أدوات المساعد الإداري. التنفيذ دائماً على السيرفر مع فحص الصلاحيات.
const HEX = /^#[0-9A-Fa-f]{6}$/;
const ROLES = ['student', 'admin', 'super_admin'];
const ROLE_AR = { student: 'طالب', admin: 'مشرف', super_admin: 'مشرف عام' };

export const TOOL_DEFS = [
  { type: 'function', name: 'get_theme', description: 'يعرض ألوان وتصميم التطبيق الحالي.', parameters: { type: 'object', properties: {} } },
  {
    type: 'function', name: 'update_theme',
    description: 'يغيّر ألوان وتصميم التطبيق فوراً لكل المستخدمين. الألوان بصيغة HEX مثل #FF5733. أرسل فقط ما يراد تغييره.',
    parameters: {
      type: 'object',
      properties: {
        primary: { type: 'string', description: 'اللون الأساسي' },
        secondary: { type: 'string', description: 'اللون الثانوي' },
        background: { type: 'string', description: 'لون الخلفية' },
        surface: { type: 'string', description: 'لون البطاقات والأسطح' },
        text: { type: 'string', description: 'لون النص' },
        darkMode: { type: 'boolean', description: 'الوضع الداكن' },
        backgroundImageUrl: { type: 'string', description: 'رابط https لصورة خلفية، أو نص فارغ لإزالتها' },
      },
    },
  },
  {
    type: 'function', name: 'list_users', description: 'يعرض المستخدمين (حتى 20)، مع بحث اختياري بالاسم أو الإيميل.',
    parameters: { type: 'object', properties: { search: { type: 'string' } } },
  },
  { type: 'function', name: 'get_stats', description: 'عدد المستخدمين حسب الدور.', parameters: { type: 'object', properties: {} } },
  {
    type: 'function', name: 'set_user_role',
    description: 'يغيّر دور مستخدم. إجراء حساس: سيظهر للمدير زر تأكيد قبل التنفيذ. للمشرف العام فقط.',
    parameters: {
      type: 'object',
      properties: { email: { type: 'string' }, role: { type: 'string', enum: ROLES } },
      required: ['email', 'role'],
    },
  },
  { type: 'function', name: 'list_screens', description: 'يعرض قائمة الشاشات/الصفحات المخصصة الموجودة.', parameters: { type: 'object', properties: {} } },
  {
    type: 'function', name: 'get_screen', description: 'يقرأ تصميم شاشة (JSON). استدعه قبل التعديل.',
    parameters: { type: 'object', properties: { screen: { type: 'string', description: 'مثل home' } }, required: ['screen'] },
  },
  {
    type: 'function', name: 'update_screen',
    description: 'يحفظ تصميماً كاملاً جديداً لشاشة أو ينشئ صفحة جديدة (المعرف حروف إنجليزية صغيرة وأرقام). يظهر للطلاب فوراً. يُحفظ نسخة سابقة للتراجع.',
    parameters: {
      type: 'object',
      properties: { screen: { type: 'string' }, layout: { type: 'object', description: 'شجرة العناصر الكاملة، الجذر column أو row' } },
      required: ['screen', 'layout'],
    },
  },
  {
    type: 'function', name: 'revert_screen', description: 'يتراجع عن آخر تعديل في شاشة.',
    parameters: { type: 'object', properties: { screen: { type: 'string' } }, required: ['screen'] },
  },
  {
    type: 'function', name: 'create_codes',
    description: 'ينشئ أكواد هدية لتفعيل الحساب مجاناً. للمشرف العام فقط وبتأكيد. الأكواد تظهر على شاشة المدير فقط، لا تنطقها بصوتك.',
    parameters: {
      type: 'object',
      properties: {
        count: { type: 'integer', description: '1 إلى 100' },
        duration_days: { type: 'integer', description: 'عدد أيام الاشتراك، 0 = مدى الحياة' },
        max_uses: { type: 'integer', description: 'عدد مرات استخدام الكود الواحد (افتراضي 1)' },
        note: { type: 'string', description: 'ملاحظة مثل اسم الفصل' },
      },
      required: ['count', 'duration_days'],
    },
  },
  { type: 'function', name: 'list_codes', description: 'يعرض آخر 20 كود مع حالة استخدامها.', parameters: { type: 'object', properties: {} } },
  {
    type: 'function', name: 'revoke_code', description: 'يلغي كوداً. للمشرف العام فقط.',
    parameters: { type: 'object', properties: { code: { type: 'string' } }, required: ['code'] },
  },
  {
    type: 'function', name: 'request_code_change',
    description: 'يطلب من مبرمج الذكاء الاصطناعي كتابة تعديل في كود التطبيق (Dart فقط). ينشئ طلباً على GitHub ويفتح الذكاء الاصطناعي Pull Request بعد دقائق. للمشرف العام فقط.',
    parameters: {
      type: 'object',
      properties: {
        title: { type: 'string', description: 'عنوان قصير للتعديل' },
        description: { type: 'string', description: 'وصف تفصيلي لما يريده المدير بلغة واضحة' },
      },
      required: ['title', 'description'],
    },
  },
  { type: 'function', name: 'list_code_changes', description: 'يعرض طلبات تعديل الكود المفتوحة وحالة الفحص الآلي لكل منها.', parameters: { type: 'object', properties: {} } },
  {
    type: 'function', name: 'merge_code_change',
    description: 'يعتمد تعديل كود (يدمجه) بعد نجاح الفحص الآلي وبتأكيد المدير. الدمج لا ينشره للطلاب. للمشرف العام فقط.',
    parameters: { type: 'object', properties: { pr_number: { type: 'integer' } }, required: ['pr_number'] },
  },
  {
    type: 'function', name: 'publish_update',
    description: 'ينشر تحديث الكود الحالي كتحديث فوري. staging = تجريبي للمشرفين فقط. stable = لكل الطلاب، ولا يُسمح به قبل نجاح نشر staging لنفس النسخة. بتأكيد المدير. للمشرف العام فقط.',
    parameters: { type: 'object', properties: { track: { type: 'string', enum: ['staging', 'stable'] } }, required: ['track'] },
  },
  { type: 'function', name: 'get_update_status', description: 'حالة آخر عمليات نشر التحديثات.', parameters: { type: 'object', properties: {} } },
  {
    type: 'function', name: 'study_report',
    description: 'تقرير مذاكرة مجمّع (عدد الجلسات، الدقائق، متوسط التركيز، مرات مغادرة التطبيق). مع email لطالب محدد، وبدونه لأضعف الطلاب تركيزاً. أرقام فقط، لا توجد صور.',
    parameters: { type: 'object', properties: { email: { type: 'string' }, days: { type: 'integer', description: '1 إلى 90، الافتراضي 7' } } },
  },
  {
    type: 'function', name: 'presence_report',
    description: 'تقرير تواجد الطلاب في مكان المذاكرة خلال أوقات جدولهم فقط (نسبة التواجد وعدد الفحوصات). لا توجد إحداثيات ولا تتبع لحظي. للمشرف العام فقط.',
    parameters: { type: 'object', properties: { email: { type: 'string' }, days: { type: 'integer', description: '1 إلى 30، الافتراضي 7' } } },
  },
  {
    type: 'function', name: 'list_plans', description: 'يعرض كل باقات الشحن (نشطة وموقوفة).', parameters: { type: 'object', properties: {} } },
  {
    type: 'function', name: 'create_plan',
    description: 'ينشئ باقة شحن جديدة (مثلاً باقة مخصصة لولي أمر). المعرّف id بالإنجليزية بدون مسافات.',
    parameters: {
      type: 'object',
      properties: {
        id: { type: 'string' }, name: { type: 'string', description: 'الاسم الظاهر للطالب' },
        days: { type: 'integer', description: 'مدة التفعيل بالأيام' }, price_egp: { type: 'number', description: 'السعر بالجنيه' },
      },
      required: ['id', 'name', 'days', 'price_egp'],
    },
  },
  {
    type: 'function', name: 'set_plan_active',
    description: 'يوقف أو يعيد تفعيل باقة شحن (لا يحذفها حتى لا تختفي من سجلات الدفع القديمة).',
    parameters: { type: 'object', properties: { id: { type: 'string' }, active: { type: 'boolean' } }, required: ['id', 'active'] },
  },
];

const SENSITIVE = new Set(['set_user_role']);

async function audit(db, actor, tool, args, ok) {
  try { await db.from('admin_audit').insert({ actor_id: actor.id, tool, args, ok }); } catch { /* ignore */ }
}

const ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
function genCode() {
  let s = '';
  for (const x of crypto.randomBytes(12)) s += ALPHABET[x % ALPHABET.length];
  return s.match(/.{4}/g).join('-');
}
const screenId = (v) => (typeof v === 'string' && /^[a-z0-9_-]{1,30}$/.test(v) ? v : null);

// ---------- GitHub (تعديل الكود ونشر التحديثات) ----------
async function gh(path, method = 'GET', body) {
  const { GITHUB_TOKEN, GITHUB_REPO } = process.env;
  if (!GITHUB_TOKEN || !GITHUB_REPO) { const e = new Error('github_not_configured'); e.notConfigured = true; throw e; }
  const r = await fetch(`https://api.github.com/repos/${GITHUB_REPO}${path}`, {
    method,
    headers: {
      Authorization: `Bearer ${GITHUB_TOKEN}`,
      Accept: 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'Content-Type': 'application/json',
      'User-Agent': 'study-app-backend',
    },
    body: body ? JSON.stringify(body) : undefined,
  });
  const text = await r.text();
  let data = null;
  try { data = text ? JSON.parse(text) : null; } catch { /* ignore */ }
  if (!r.ok) { const e = new Error(`github_${r.status}`); e.detail = data?.message; throw e; }
  return data;
}
const BRANCH = () => process.env.GITHUB_BRANCH || 'main';
const CI_JOB = 'analyze-and-test';
const CI_AR = { passing: 'ناجح', failing: 'فاشل', pending: 'قيد التنفيذ', none: 'لم يبدأ بعد' };

async function ciState(sha) {
  const { check_runs } = await gh(`/commits/${sha}/check-runs?per_page=50`);
  const runs = (check_runs || []).filter((c) => c.name === CI_JOB);
  if (!runs.length) return 'none';
  if (runs.some((c) => c.status !== 'completed')) return 'pending';
  return runs.every((c) => ['success', 'skipped', 'neutral'].includes(c.conclusion)) ? 'passing' : 'failing';
}

export async function runTool(db, name, args, actor, confirmed) {
  if (!TOOL_DEFS.some((t) => t.name === name)) return { ok: false, error: 'unknown_tool' };
  if (!['admin', 'super_admin'].includes(actor.role)) return { ok: false, error: 'forbidden' };
  args = args && typeof args === 'object' ? args : {};

  try {
    switch (name) {
      case 'get_theme': {
        const { data } = await db.from('app_config').select('value').eq('key', 'theme').single();
        return { ok: true, theme: data.value };
      }
      case 'update_theme': {
        const { data: cur } = await db.from('app_config').select('value').eq('key', 'theme').single();
        const next = { ...cur.value };
        for (const k of ['primary', 'secondary', 'background', 'surface', 'text']) {
          if (args[k] === undefined) continue;
          if (!HEX.test(args[k])) return { ok: false, error: `لون غير صالح في ${k}، لازم HEX مثل #FF5733` };
          next[k] = args[k];
        }
        if (typeof args.darkMode === 'boolean') next.darkMode = args.darkMode;
        if (args.backgroundImageUrl !== undefined) {
          if (args.backgroundImageUrl === '') next.backgroundImageUrl = null;
          else if (/^https:\/\//.test(args.backgroundImageUrl)) next.backgroundImageUrl = args.backgroundImageUrl;
          else return { ok: false, error: 'رابط الصورة لازم يبدأ بـ https' };
        }
        await db.from('app_config').upsert({ key: 'theme', value: next, updated_at: new Date().toISOString() });
        await audit(db, actor, name, args, true);
        return { ok: true, theme: next };
      }
      case 'list_users': {
        let q = db.from('profiles').select('email,full_name,role').order('created_at', { ascending: false }).limit(20);
        const s = String(args.search || '').replace(/[^\p{L}\p{N}@._ -]/gu, '').slice(0, 50);
        if (s) q = q.or(`email.ilike.%${s}%,full_name.ilike.%${s}%`);
        const { data, error } = await q;
        if (error) return { ok: false, error: 'db_error' };
        return { ok: true, users: data };
      }
      case 'get_stats': {
        const { data } = await db.from('profiles').select('role');
        const counts = { student: 0, admin: 0, super_admin: 0 };
        for (const r of data || []) counts[r.role] = (counts[r.role] || 0) + 1;
        return { ok: true, total: (data || []).length, counts };
      }
      case 'list_screens': {
        const { data } = await db.from('app_screens').select('id,updated_at');
        return { ok: true, screens: data };
      }
      case 'get_screen': {
        const id = screenId(args.screen);
        if (!id) return { ok: false, error: 'معرف شاشة غير صالح' };
        const { data } = await db.from('app_screens').select('layout').eq('id', id).maybeSingle();
        return data ? { ok: true, layout: data.layout } : { ok: false, error: 'الشاشة غير موجودة' };
      }
      case 'update_screen': {
        const id = screenId(args.screen);
        if (!id) return { ok: false, error: 'معرف شاشة غير صالح' };
        const v = validateLayout(args.layout);
        if (!v.ok) return { ok: false, error: `التصميم مرفوض: ${v.error}` };
        const { data: cur } = await db.from('app_screens').select('layout').eq('id', id).maybeSingle();
        if (cur) await db.from('screen_history').insert({ screen: id, layout: cur.layout, actor_id: actor.id });
        await db.from('app_screens').upsert({ id, layout: v.layout, updated_at: new Date().toISOString() });
        await audit(db, actor, name, { screen: id, nodes: v.count }, true);
        return { ok: true, screen: id, nodes: v.count };
      }
      case 'revert_screen': {
        const id = screenId(args.screen);
        if (!id) return { ok: false, error: 'معرف شاشة غير صالح' };
        const { data: h } = await db.from('screen_history').select('id,layout').eq('screen', id).order('created_at', { ascending: false }).limit(1).maybeSingle();
        if (!h) return { ok: false, error: 'لا توجد نسخة سابقة' };
        await db.from('app_screens').upsert({ id, layout: h.layout, updated_at: new Date().toISOString() });
        await db.from('screen_history').delete().eq('id', h.id);
        await audit(db, actor, name, { screen: id }, true);
        return { ok: true, screen: id };
      }
      case 'create_codes': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const count = Math.trunc(Number(args.count));
        const days = Math.trunc(Number(args.duration_days));
        const maxUses = args.max_uses === undefined ? 1 : Math.trunc(Number(args.max_uses));
        if (!(count >= 1 && count <= 100)) return { ok: false, error: 'العدد من 1 إلى 100' };
        if (!(days >= 0 && days <= 3650)) return { ok: false, error: 'المدة من 0 إلى 3650 يوم' };
        if (!(maxUses >= 1 && maxUses <= 1000)) return { ok: false, error: 'مرات الاستخدام من 1 إلى 1000' };
        const note = String(args.note || '').slice(0, 100);
        if (!confirmed) {
          return { needs_confirmation: true, summary: `إنشاء ${count} كود هدية، ${days === 0 ? 'مدى الحياة' : `${days} يوم`}، كل كود يُستخدم ${maxUses} مرة${note ? ` (${note})` : ''}` };
        }
        const rows = Array.from({ length: count }, () => ({
          code: genCode(), duration_days: days === 0 ? null : days, max_uses: maxUses, note, created_by: actor.id,
        }));
        const { error } = await db.from('access_codes').insert(rows);
        if (error) return { ok: false, error: 'db_error' };
        await audit(db, actor, name, { count, days, maxUses, note }, true);
        return { ok: true, count, codes: rows.map((r) => r.code) };
      }
      case 'list_codes': {
        const { data } = await db.from('access_codes').select('code,uses,max_uses,duration_days,active,note').order('created_at', { ascending: false }).limit(20);
        return { ok: true, codes: data };
      }
      case 'revoke_code': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const code = String(args.code || '').trim().toUpperCase();
        const { data } = await db.from('access_codes').update({ active: false }).eq('code', code).select('code');
        if (!data?.length) return { ok: false, error: 'الكود غير موجود' };
        await audit(db, actor, name, { code }, true);
        return { ok: true, code };
      }
      case 'request_code_change': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const title = String(args.title || '').trim().slice(0, 120);
        const desc = String(args.description || '').trim().slice(0, 4000);
        if (!title || !desc) return { ok: false, error: 'العنوان والوصف مطلوبان' };
        const issue = await gh('/issues', 'POST', {
          title: `[تعديل] ${title}`,
          body: `@claude نفّذ التعديل التالي في التطبيق واتبع ملف CLAUDE.md بدقة، ثم افتح Pull Request.\n\n${desc}`,
        });
        await audit(db, actor, name, { title, issue: issue.number }, true);
        return { ok: true, issue: issue.number, url: issue.html_url, note: 'سيفتح الذكاء الاصطناعي طلب تعديل (Pull Request) خلال دقائق. اسأل عن حالته لاحقاً.' };
      }
      case 'list_code_changes': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const prs = await gh('/pulls?state=open&per_page=10');
        const out = await Promise.all(prs.map(async (p) => ({
          number: p.number, title: p.title, url: p.html_url, draft: p.draft,
          ci: CI_AR[await ciState(p.head.sha)],
        })));
        return { ok: true, pull_requests: out };
      }
      case 'merge_code_change': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const n = Math.trunc(Number(args.pr_number));
        if (!(n > 0)) return { ok: false, error: 'رقم الطلب غير صالح' };
        const pr = await gh(`/pulls/${n}`);
        if (pr.state !== 'open' || pr.draft) return { ok: false, error: 'الطلب غير مفتوح أو ما زال مسودة' };
        if (pr.head.repo?.full_name !== process.env.GITHUB_REPO) return { ok: false, error: 'الطلب من مستودع خارجي، مرفوض' };
        const ci = await ciState(pr.head.sha);
        if (ci !== 'passing') return { ok: false, error: `لا يمكن الاعتماد: الفحص الآلي ${CI_AR[ci]}` };
        if (!confirmed) {
          return { needs_confirmation: true, summary: `اعتماد التعديل #${n} «${pr.title}» (الفحص الآلي ناجح). الاعتماد لا ينشره للطلاب، النشر خطوة منفصلة.` };
        }
        await gh(`/pulls/${n}/merge`, 'PUT', { merge_method: 'squash', sha: pr.head.sha });
        await audit(db, actor, name, { pr: n, title: pr.title }, true);
        return { ok: true, pr: n };
      }
      case 'publish_update': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const track = args.track;
        if (!['staging', 'stable'].includes(track)) return { ok: false, error: 'المسار staging أو stable' };
        if (track === 'stable') {
          const head = await gh(`/commits/${BRANCH()}`);
          const runs = await gh('/actions/workflows/shorebird-patch.yml/runs?per_page=10');
          const staged = (runs.workflow_runs || []).some((r) =>
            r.conclusion === 'success' && r.head_sha === head.sha && String(r.display_title).startsWith('Patch staging'));
          if (!staged) return { ok: false, error: 'لازم أولاً نشر staging بنجاح لنفس النسخة وتجربته على هاتفك قبل النشر للطلاب' };
        }
        if (!confirmed) {
          return { needs_confirmation: true, summary: track === 'stable'
            ? 'نشر التحديث لكل الطلاب الآن. هل جربته على هاتفك وتأكدت أنه سليم؟'
            : 'نشر تحديث تجريبي يصل لحسابات المشرفين فقط لتجربته' };
        }
        await gh('/actions/workflows/shorebird-patch.yml/dispatches', 'POST', { ref: BRANCH(), inputs: { track, release_version: 'latest' } });
        await audit(db, actor, name, { track }, true);
        return { ok: true, track, note: 'بدأ النشر ويستغرق بضع دقائق. اسأل عن الحالة لاحقاً.' };
      }
      case 'get_update_status': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const runs = await gh('/actions/workflows/shorebird-patch.yml/runs?per_page=5');
        return { ok: true, runs: (runs.workflow_runs || []).map((r) => ({ title: r.display_title, status: r.status, conclusion: r.conclusion, url: r.html_url, at: r.created_at })) };
      }
      case 'study_report': {
        const days = Math.min(90, Math.max(1, Math.trunc(Number(args.days)) || 7));
        const since = new Date(Date.now() - days * 86400000).toISOString();
        let q = db.from('study_sessions')
          .select('user_id,actual_seconds,focus_percent,left_app_count,ended_early,profiles(email)')
          .gte('created_at', since).limit(2000);
        if (args.email) {
          const { data: t } = await db.from('profiles').select('id').ilike('email', String(args.email).trim()).maybeSingle();
          if (!t) return { ok: false, error: 'لا يوجد مستخدم بهذا الإيميل' };
          q = q.eq('user_id', t.id);
        }
        const { data, error } = await q;
        if (error) return { ok: false, error: 'db_error' };
        const agg = (rows) => {
          const secs = rows.reduce((a, r) => a + r.actual_seconds, 0);
          const w = rows.reduce((a, r) => a + r.focus_percent * r.actual_seconds, 0);
          return {
            sessions: rows.length,
            total_minutes: Math.round(secs / 60),
            avg_focus_percent: secs ? Math.round(w / secs) : null,
            left_app_total: rows.reduce((a, r) => a + r.left_app_count, 0),
            early_ends: rows.filter((r) => r.ended_early).length,
          };
        };
        const out = { ok: true, days, ...agg(data || []) };
        if (!args.email) {
          const by = new Map();
          for (const r of data || []) { const k = r.profiles?.email || r.user_id; by.set(k, [...(by.get(k) || []), r]); }
          out.lowest_focus = [...by.entries()].map(([email, rows]) => ({ email, ...agg(rows) }))
            .filter((x) => x.total_minutes >= 10).sort((a, b) => a.avg_focus_percent - b.avg_focus_percent).slice(0, 5);
        }
        return out;
      }
      case 'presence_report': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        const days = Math.min(30, Math.max(1, Math.trunc(Number(args.days)) || 7));
        const since = new Date(Date.now() - days * 86400000).toISOString();
        let q = db.from('presence_checks').select('user_id,at_place,at,profiles(email)').eq('in_window', true).gte('at', since).limit(5000);
        if (args.email) {
          const { data: t } = await db.from('profiles').select('id').ilike('email', String(args.email).trim()).maybeSingle();
          if (!t) return { ok: false, error: 'لا يوجد مستخدم بهذا الإيميل' };
          q = q.eq('user_id', t.id);
        }
        const { data, error } = await q;
        if (error) return { ok: false, error: 'db_error' };
        const by = new Map();
        for (const r of data || []) { const k = r.profiles?.email || r.user_id; by.set(k, [...(by.get(k) || []), r]); }
        const students = [...by.entries()].map(([email, rows]) => ({
          email,
          checks: rows.length,
          at_place_percent: Math.round((rows.filter((r) => r.at_place).length * 100) / rows.length),
          last_check: rows.map((r) => r.at).sort().at(-1),
        })).sort((a, b) => a.at_place_percent - b.at_place_percent).slice(0, 10);
        return { ok: true, days, students, note: 'الأرقام تخص أوقات الجدول فقط، ولا توجد بيانات للطلاب الذين لم يفعّلوا المتابعة.' };
      }
      case 'list_plans': {
        const { data } = await db.from('plans').select('id,name,days,price_egp,active').order('sort');
        return { ok: true, plans: data || [] };
      }
      case 'create_plan': {
        const id = String(args.id || '').trim().toLowerCase();
        if (!/^[a-z0-9_-]{2,30}$/.test(id)) return { ok: false, error: 'المعرّف يجب أن يكون إنجليزياً بدون مسافات (2-30 حرفاً)' };
        const planName = String(args.name || '').slice(0, 60);
        const days = Math.trunc(Number(args.days));
        const price = Number(args.price_egp);
        if (!planName) return { ok: false, error: 'الاسم مطلوب' };
        if (!(days >= 1 && days <= 3650)) return { ok: false, error: 'المدة من 1 إلى 3650 يوم' };
        if (!(price > 0 && price <= 100000)) return { ok: false, error: 'السعر غير صالح' };
        const { data: existing } = await db.from('plans').select('id').eq('id', id).maybeSingle();
        if (existing) return { ok: false, error: 'المعرّف مستخدم بالفعل' };
        const { error } = await db.from('plans').insert({ id, name: planName, days, price_egp: price, created_by: actor.id, sort: 100 });
        if (error) return { ok: false, error: 'db_error' };
        await audit(db, actor, name, { id, days, price }, true);
        return { ok: true, id, name: planName, days, price_egp: price };
      }
      case 'set_plan_active': {
        const id = String(args.id || '').trim().toLowerCase();
        const { data: plan } = await db.from('plans').select('id').eq('id', id).maybeSingle();
        if (!plan) return { ok: false, error: 'باقة غير موجودة' };
        await db.from('plans').update({ active: args.active === true }).eq('id', id);
        await audit(db, actor, name, { id, active: args.active === true }, true);
        return { ok: true, id, active: args.active === true };
      }
            case 'set_user_role': {
        if (actor.role !== 'super_admin') return { ok: false, error: 'هذا الإجراء للمشرف العام فقط' };
        if (!ROLES.includes(args.role)) return { ok: false, error: 'دور غير صالح' };
        const email = String(args.email || '').trim().toLowerCase();
        const { data: target } = await db.from('profiles').select('id,email,role').ilike('email', email).maybeSingle();
        if (!target) return { ok: false, error: 'لا يوجد مستخدم بهذا الإيميل' };
        if (target.id === actor.id) return { ok: false, error: 'لا يمكنك تغيير دورك أنت' };
        if (SENSITIVE.has(name) && !confirmed) {
          return { needs_confirmation: true, summary: `تغيير دور ${target.email} من «${ROLE_AR[target.role]}» إلى «${ROLE_AR[args.role]}»` };
        }
        await db.from('profiles').update({ role: args.role }).eq('id', target.id);
        await audit(db, actor, name, { email: target.email, role: args.role }, true);
        return { ok: true, email: target.email, role: args.role };
      }
    }
  } catch (e) {
    if (e.notConfigured) return { ok: false, error: 'ربط GitHub غير مفعّل بعد على السيرفر (GITHUB_TOKEN و GITHUB_REPO)' };
    console.error('tool error', name, e.message, e.detail || '');
    await audit(db, actor, name, args, false);
    return { ok: false, error: 'server_error' };
  }
}
