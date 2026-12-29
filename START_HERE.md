# مذاكرتي — خطوات التشغيل

## 1) قاعدة البيانات (Supabase)
شغّل بالترتيب في SQL Editor: schema.sql ← schema_v2 ← v3 ← v4 ← v5 ← v6 ← v7 (كلها في backend/).

## 2) الـ Backend (جاهز ومُختبَر)
cd backend && cp .env.example .env   # املأ المفاتيح
npm install && npm start             # /health يرجع {"ok":true}
انشره على Render / Railway / Fly.io.

## 3) التطبيق (أندرويد)
SUPABASE_URL=... SUPABASE_ANON_KEY=... BACKEND_URL=https://... ./build_app.sh
(يحتاج Flutter + Android SDK؛ الناتج APK في build_project/build/app/outputs/flutter-apk/)
iOS: اتبع README.md و STUDY_MODE.md و LOCATION_BACKGROUND.md داخل app/ (Info.plist و Podfile).

## شاشة الأذونات عند أول دخول
الطالب يشوف شاشة توضح الكاميرا/الموقع/التنبيهات، ولازم يوافق (checkbox) قبل ما تظهر نوافذ النظام. لا يدخل التطبيق إلا بعد منح الثلاثة. (app/lib/screens/onboarding_screen.dart)
على iOS تأكد في Podfile من: PERMISSION_CAMERA=1 و PERMISSION_NOTIFICATIONS=1.

## الشحن عبر فوري
1. شغّل backend/schema_v6.sql (⚠️ الأسعار تجريبية: غيّرها من جدول plans).
2. من حساب تاجر FawryPay ضع في .env: FAWRY_MERCHANT_CODE و FAWRY_SECURE_KEY (و FAWRY_PRODUCTION=true عند الإطلاق، وجرّب أولاً على staging).
3. في لوحة فوري اضبط Server Notification V2 على: https://عنوان-السيرفر/payments/fawry/callback
4. الكود (الهدية) يفضل شغال بجانب الشحن. التفعيل يتم فقط بعد أن يسأل السيرفر فوري مباشرة ويتأكد أن المبلغ مدفوع.

## وسائل الدفع الإضافية (فيزا + محافظ)
1. شغّل backend/schema_v7.sql (بعد v6).
2. افتح حساب Paymob (accept.paymob.com)، وفعّل من حسابك: الكروت، وVodafone Cash، وOrange Cash، وWe Pay، وe&money (اسألهم لو مش مفعّلين افتراضياً).
3. حط في .env: PAYMOB_SECRET_KEY, PAYMOB_PUBLIC_KEY, PAYMOB_HMAC_SECRET, PAYMOB_INTEGRATION_IDS (أرقام integration IDs مفصولة بفاصلة)، وPUBLIC_BACKEND_URL (رابط السيرفر العام).
4. في لوحة Paymob اضبط Webhook على: https://عنوان-السيرفر/payments/paymob/callback
5. الطالب بيختار "فيزا / محافظ" من شاشة شحن الحساب، يُفتح متصفح لصفحة Paymob وفيها يختار الوسيلة (فيزا/فودافون كاش/اتصالات كاش/وي كاش/أورانج كاش)، وبعد الدفع يرجع للتطبيق ويدوس "تحقق من الدفع".
6. فوري يفضل شغال جنباً إلى جنب (التفعيل عن طريقه يتم بسحب الحالة مباشرة، وPaymob عن طريق Webhook موقّع بـ HMAC).

## باقات مخصصة لأولياء الأمور
المساعد الإداري عنده أدوات جديدة: list_plans، create_plan (باقة جديدة بأي مدة وسعر)، set_plan_active (إيقاف باقة قديمة). قل له مثلاً: «اعمل باقة اسمها (باقة أحمد) مدتها 45 يوم بـ 250 جنيه».

## الشخصية الكرتونية ونداءات التركيز
وضع المذاكرة بقى فيه "المعلم الذكي" كشخصية كرتونية (lib/widgets/tutor_avatar.dart) بتتغيّر تعابيرها وتظهر كلام الملاحظة (ركّز / تعبان / ممتاز) بدل الشريط النصي القديم.
المعلم الصوتي الحقيقي (المحادثة بالصوت) ما زال منفصلاً عن وضع المذاكرة في هذا الإصدار؛ دمج الاتنين في جلسة واحدة (يشرح بالصوت فعلياً ويقول "ركّز" أثناء المذاكرة) يحتاج تصميم أعمق (تشغيل الصوت والكاميرا معاً، واستهلاك بيانات أعلى) — قولّي لو عايز أبنيه في خطوة تالية.
الشخصية بتقدّم نفسها باسم "المعلم الذكي" ومش بتقول إنها ChatGPT أو OpenAI لو الطالب سأل.
