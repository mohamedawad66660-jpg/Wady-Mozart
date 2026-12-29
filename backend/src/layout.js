// التحقق من تصميم الشاشات قبل حفظه. أي شيء خارج القائمة البيضاء يُرفض.
const TYPES = new Set(['column', 'row', 'text', 'button', 'card', 'image', 'icon', 'spacer', 'divider']);
const ICONS = new Set(['school', 'mic', 'star', 'book', 'settings', 'admin', 'timer', 'trophy', 'home', 'key', 'heart', 'bolt']);
const TOKENS = new Set(['primary', 'secondary', 'surface', 'text', 'background']);
const ROLES = new Set(['student', 'admin', 'super_admin']);
const SCREENS = new Set(['voice', 'admin', 'redeem', 'study', 'plan', 'shop', 'page']);
const HEX = /^#[0-9A-Fa-f]{6}$/;
const MAX_NODES = 150, MAX_DEPTH = 8, MAX_CHILDREN = 30;

const isColor = (v) => typeof v === 'string' && (HEX.test(v) || TOKENS.has(v));
const inRange = (v, a, b) => typeof v === 'number' && Number.isFinite(v) && v >= a && v <= b;

function action(a) {
  if (!a || typeof a !== 'object') throw new Error('action غير صالح');
  if (a.type === 'logout') return { type: 'logout' };
  if (a.type === 'navigate' && SCREENS.has(a.screen)) {
    if (a.screen === 'page') {
      if (typeof a.pageId !== 'string' || !/^[a-z0-9_-]{1,30}$/.test(a.pageId)) throw new Error('pageId غير صالح');
      return { type: 'navigate', screen: 'page', pageId: a.pageId };
    }
    return { type: 'navigate', screen: a.screen };
  }
  throw new Error('action غير مدعوم');
}

function node(n, depth, st) {
  if (!n || typeof n !== 'object' || Array.isArray(n)) throw new Error('عنصر غير صالح');
  if (depth > MAX_DEPTH) throw new Error('التداخل أعمق من المسموح');
  if (++st.count > MAX_NODES) throw new Error('عدد العناصر أكبر من المسموح (150)');
  if (!TYPES.has(n.type)) throw new Error(`نوع عنصر غير مدعوم: ${n.type}`);
  const o = { type: n.type };

  if (n.text !== undefined) {
    if (typeof n.text !== 'string' || n.text.length > 500) throw new Error('نص غير صالح');
    o.text = n.text;
  }
  for (const k of ['color', 'background']) {
    if (n[k] !== undefined) { if (!isColor(n[k])) throw new Error(`لون غير صالح في ${k}`); o[k] = n[k]; }
  }
  const ranges = { size: [8, 80], spacing: [0, 64], padding: [0, 64], radius: [0, 48], height: [0, 600] };
  for (const [k, [a, b]] of Object.entries(ranges)) {
    if (n[k] !== undefined) { if (!inRange(n[k], a, b)) throw new Error(`قيمة ${k} خارج المدى ${a}-${b}`); o[k] = n[k]; }
  }
  const enums = { weight: ['normal', 'bold'], align: ['start', 'center', 'end'], style: ['filled', 'outlined', 'text'] };
  for (const [k, vals] of Object.entries(enums)) {
    if (n[k] !== undefined) { if (!vals.includes(n[k])) throw new Error(`قيمة ${k} غير صالحة`); o[k] = n[k]; }
  }
  if (n.url !== undefined) {
    if (typeof n.url !== 'string' || !/^https:\/\//.test(n.url) || n.url.length > 500) throw new Error('رابط الصورة لازم https');
    o.url = n.url;
  }
  if (n.name !== undefined) { if (!ICONS.has(n.name)) throw new Error(`أيقونة غير موجودة: ${n.name}`); o.name = n.name; }
  if (n.visibleFor !== undefined) {
    if (!Array.isArray(n.visibleFor) || !n.visibleFor.every((r) => ROLES.has(r))) throw new Error('visibleFor غير صالح');
    o.visibleFor = n.visibleFor;
  }
  if (n.action !== undefined) o.action = action(n.action);
  if (n.type === 'image' && !o.url) throw new Error('الصورة تحتاج url');
  if (n.children !== undefined) {
    if (!Array.isArray(n.children) || n.children.length > MAX_CHILDREN) throw new Error('children غير صالح');
    o.children = n.children.map((c) => node(c, depth + 1, st));
  }
  return o;
}

export function validateLayout(input) {
  let layout = input;
  if (typeof layout === 'string') { try { layout = JSON.parse(layout); } catch { return { ok: false, error: 'JSON غير صالح' }; } }
  const st = { count: 0 };
  try { return { ok: true, layout: node(layout, 1, st), count: st.count }; }
  catch (e) { return { ok: false, error: e.message }; }
}
