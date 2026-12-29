# الخلفية والموقع: الإعداد الأصلي (قبل أول إصدار للمتجر)

الإذن والخدمات الأصلية لا تُضاف بالتحديث الفوري. أضفها **قبل أول `shorebird release`**.

## Android
في `android/app/src/main/AndroidManifest.xml` قبل `<application>`:
```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
<uses-permission android:name="android.permission.WAKE_LOCK"/>
```
- **لا نستخدم** `ACCESS_BACKGROUND_LOCATION`: الخدمة تبدأ والتطبيق مفتوح (أثناء الاستخدام) ثم تستمر في الخلفية بإشعار ظاهر. هذا أخف في مراجعة Google Play.
- إن ظهر خطأ خدمة، تأكد أن مانيفست مكتبة geolocator يضيف الخدمة بنوع `location` (يحدث تلقائياً غالباً).

## iOS
في `ios/Runner/Info.plist`:
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>نستخدم موقعك خلال أوقات جدول المذاكرة فقط لنتحقق من وجودك في مكان المذاكرة.</string>
<key>UIBackgroundModes</key>
<array><string>location</string></array>
```
وفي `ios/Podfile` أضف تعريفات permission_handler: `PERMISSION_CAMERA=1` و`PERMISSION_NOTIFICATIONS=1`. وفي Xcode: Signing & Capabilities ← Background Modes ← Location updates.

## كيف تعمل (وحدودها بصراحة)
- الطالب يحدد جدوله ومكانه ويفعّل المتابعة بنفسه بعد موافقة صريحة، ويستطيع إيقافها وحذف بياناتها في أي وقت.
- تبدأ المتابعة **عندما يفتح الطالب التطبيق داخل وقت من جدوله** (أو يبدأ وضع المذاكرة)، ثم تستمر في الخلفية وعند قفل الشاشة حتى نهاية الوقت وتتوقف تلقائياً.
- **لا يمكن** تشغيلها تلقائياً وقت الجدول والتطبيق مغلق تماماً: iOS وأندرويد الحديث يمنعان ذلك للتطبيقات. الحل المقترح: إشعار تذكير عند بداية كل وقت يفتح التطبيق (خطوة قادمة).
- أندرويد: غالباً تستمر بعد سحب التطبيق من الشاشات الأخيرة لأنها خدمة ظاهرة، لكن بعض الشركات (شاومي، هواوي، سامسونج مع توفير البطارية) توقفها؛ يلزم استثناء التطبيق من تحسين البطارية.
- iPhone: إغلاق التطبيق بالقوة (السحب لأعلى من مبدّل التطبيقات) يوقفها حتى يُفتح التطبيق من جديد.
- لا تُخزَّن إحداثيات ولا مسارات: يُرسل فقط «في المكان / خارجه» وتقريب المسافة لأقرب 50 متراً كل 5 دقائق تقريباً.

## للمتجر
- Google Play: نموذج «Foreground service» (نوع location) مع فيديو يوضح الميزة، وقسم Data safety، وسياسة الخصوصية.
- Apple: اذكر الموقع في Privacy Nutrition Label، ووصف الاستخدام في Info.plist كما فوق.
- سياسة الخصوصية لازم تذكر: الكاميرا (على الجهاز فقط)، الموقع (خلال الجدول فقط، بموافقة، قابل للحذف)، ومدة الاحتفاظ (90 يوماً، شغّل `purge_old_presence` دورياً).
