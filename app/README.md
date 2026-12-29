# تطبيق مذاكرتي (Flutter) – الخطوة 2

## الإعداد (مرة واحدة)
1. ثبّت Flutter من flutter.dev
2. أنشئ مجلد المشروع الأصلي ثم انسخ ملفاتنا فوقه:
   ```
   flutter create study_app --org com.yourname --platforms android,ios
   ```
   ثم انسخ `pubspec.yaml` و مجلد `lib/` من هذا المشروع داخل `study_app` واستبدل الموجود.
3. `flutter pub get`

## الصلاحيات
**Android** – في `android/app/src/main/AndroidManifest.xml` قبل `<application>`:
```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.RECORD_AUDIO"/>
<uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS"/>
<uses-permission android:name="android.permission.BLUETOOTH"/>
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
```
وفي `android/app/build.gradle` اجعل `minSdkVersion 24` (أو `minSdk = 24`).

**iOS** – في `ios/Runner/Info.plist`:
```xml
<key>NSMicrophoneUsageDescription</key>
<string>نستخدم المايكروفون للتحدث مع المعلم الذكي</string>
```
وفي `ios/Podfile` اجعل المنصة `platform :ios, '13.0'` وأضف داخل `post_install`:
`config.build_settings['GCC_PREPROCESSOR_DEFINITIONS'] ||= ['$(inherited)', 'PERMISSION_MICROPHONE=1']`

## التشغيل
```
flutter run \
  --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=مفتاح_anon_العام \
  --dart-define=BACKEND_URL=http://IP_جهازك:3000
```
- مفتاح **anon** هو العام (آمن في التطبيق). لا تضع **service_role** ولا مفتاح OpenAI هنا أبداً.
- على الهاتف الحقيقي استخدم IP جهازك على نفس الشبكة، وعلى محاكي أندرويد `http://10.0.2.2:3000`.
- جرّب الصوت على هاتف حقيقي، فالمحاكيات ضعيفة مع المايكروفون.

## الخطوة 3: المساعد الإداري
- شغّل `schema_v2.sql` (في مجلد backend) في Supabase.
- أعد تشغيل الـ Backend. تظهر بطاقة «المساعد الإداري» في التطبيق لحسابات المشرف والمالك فقط.
- أمثلة: «غيّر اللون الأساسي لأخضر #16A34A» ، «اعرض لي المستخدمين» ، «اجعل فلان مشرفاً».

## الخطوة 4: تصميم كامل بالذكاء الاصطناعي + أكواد الهدايا
- شغّل `schema_v3.sql` (في backend) في Supabase.
- الشاشة الرئيسية الآن تُرسم من السيرفر. قل للمساعد الإداري مثلاً: «اعمل الشاشة الرئيسية بقسمين: دروس اليوم وزر المحادثة، وخلفية البطاقات زرقاء».
- «اعمل صفحة اسمها about فيها نبذة عن التطبيق وضيف زر لها في الرئيسية».
- «اعمل 20 كود هدية مدة 30 يوم لفصل 3/أ» → تظهر الأكواد على شاشتك فقط للنسخ.
- ملاحظة: الطلاب الموجودون بدون كود لن يستطيعوا استخدام الصوت، أما أنت (مشرف) فلا تحتاج كوداً.
