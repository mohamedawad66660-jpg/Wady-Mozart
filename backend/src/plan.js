// التحقق من جدول المذاكرة ومكانها.
const HHMM = /^([01]\d|2[0-3]):[0-5]\d$/;
const toMin = (s) => { const [h, m] = s.split(':').map(Number); return h * 60 + m; };

export function validatePlan(b) {
  if (!b || typeof b !== 'object') return { ok: false, error: 'bad_request' };
  const ws = b.windows ?? [];
  if (!Array.isArray(ws) || ws.length > 21) return { ok: false, error: 'bad_windows' };
  const windows = [];
  for (const w of ws) {
    const day = Math.trunc(Number(w?.day));
    if (!(day >= 1 && day <= 7)) return { ok: false, error: 'bad_day' };
    if (!HHMM.test(w?.start) || !HHMM.test(w?.end)) return { ok: false, error: 'bad_time' };
    if (toMin(w.end) <= toMin(w.start)) return { ok: false, error: 'end_before_start' };
    windows.push({ day, start: w.start, end: w.end });
  }
  let lat = b.place_lat ?? null, lng = b.place_lng ?? null;
  if ((lat === null) !== (lng === null)) return { ok: false, error: 'bad_place' };
  if (lat !== null) {
    lat = Number(lat); lng = Number(lng);
    if (!(Number.isFinite(lat) && lat >= -90 && lat <= 90 && Number.isFinite(lng) && lng >= -180 && lng <= 180)) return { ok: false, error: 'bad_place' };
  }
  const radius = b.place_radius_m === undefined ? 150 : Math.trunc(Number(b.place_radius_m));
  if (!(radius >= 50 && radius <= 1000)) return { ok: false, error: 'bad_radius' };
  const label = String(b.place_label ?? '').slice(0, 60);
  return { ok: true, plan: { windows, place_lat: lat, place_lng: lng, place_radius_m: radius, place_label: label } };
}
