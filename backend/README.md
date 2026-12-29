# Backend – الخطوة 1

## التشغيل
1. أنشئ مشروعاً في supabase.com، وشغّل `schema.sql` في SQL Editor.
2. انسخ `.env.example` إلى `.env` واملأه (المفاتيح من Supabase > Project Settings > API، والـ service_role سري).
3. `npm install` ثم `npm run dev`.
4. سجّل في التطبيق بإيميلك نفسه المكتوب في SUPER_ADMIN_EMAIL وأكد الإيميل، فتصبح Super Admin تلقائياً.

## نقاط الاتصال
| Method | Path | الصلاحية |
|---|---|---|
| GET | /health | عام |
| GET | /theme | عام (التطبيق يقرأ منه الألوان) |
| GET | /me | مسجل دخول |
| POST | /realtime/session | مسجل دخول، يرجع مفتاحاً مؤقتاً للصوت |
| PUT | /admin/theme | admin / super_admin |
| GET | /admin/users | admin / super_admin |
| PATCH | /admin/users/:id/role | super_admin فقط |

## النشر
على Render أو Railway أو Fly.io: ارفع المجلد وضع متغيرات `.env` في إعدادات المنصة.

## الخطوة: وضع المذاكرة
شغّل `schema_v4.sql` في Supabase. نقاط جديدة: POST /study/consent ، POST /study/sessions ، GET /study/sessions/mine. أداة المساعد الإداري: study_report.

## الخطوة: جدول المذاكرة والتواجد
شغّل `schema_v5.sql`. نقاط جديدة: GET/PUT /plan/mine ، POST /presence/consent ، POST /presence/revoke ، POST /presence/checkins. أداة المساعد الإداري: presence_report (للمشرف العام فقط).
