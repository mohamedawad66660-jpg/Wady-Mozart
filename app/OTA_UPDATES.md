# خط التحديثات: الذكاء الاصطناعي يكتب، أنت تعتمد، والتحديث يصل للتطبيق

```
أنت (صوتياً/كتابياً) ← المساعد الإداري ← طلب تعديل على GitHub
   ← مبرمج AI (Claude Code) يفتح Pull Request ← فحص آلي (CI)
   ← أنت تعتمد ← نشر تجريبي (staging) لهاتفك ← تجربه ← نشر لكل الطلاب (stable)
```

## ما يغطيه وما لا يغطيه
- **يغطي:** كل كود Dart (واجهات، منطق، شاشات جديدة). يصل للمستخدم عند فتح التطبيق مرتين تقريباً بدون المتجر.
- **لا يغطيه (يحتاج نسخة جديدة على المتجر):** صلاحيات جديدة، إضافات أصلية (Kotlin/Swift)، صور وخطوط جديدة داخل التطبيق، تغيير نسخة Flutter.
- هذا مسموح من Apple وGoogle طالما التحديث لا يغيّر الغرض الأساسي للتطبيق (نفس سياسة Shorebird الرسمية).

## الإعداد لمرة واحدة
1. **GitHub:** أنشئ مستودعاً خاصاً (Private) وارفع مشروع Flutter (study_app) كاملاً بعد `flutter create` ونسخ ملفاتنا.
2. **مبرمج الذكاء الاصطناعي:** ثبّت Claude GitHub App على المستودع، وأضف سر `ANTHROPIC_API_KEY` في Settings ← Secrets and variables ← Actions. (أسرع طريقة: `/install-github-app` داخل Claude Code.)
3. **Shorebird:** ثبّت الـ CLI ← `shorebird login` ← داخل المشروع `shorebird init`. افتح `shorebird.yaml` وأضف سطر `auto_update: false` (ضروري لاستخدام المسارات)، ثم ارفعه على GitHub.
4. **مفاتيح النشر:** في Shorebird Console أنشئ Service account بدور Developer ومفتاح API. في GitHub: Settings ← Environments ← أنشئ `production` وقيّده بفرع `main` فقط، وأضف داخله الأسرار: `SHOREBIRD_TOKEN` و `ANDROID_KEYSTORE_BASE64` و `ANDROID_STORE_PASSWORD` و `ANDROID_KEY_PASSWORD` و `ANDROID_KEY_ALIAS`.
5. **حماية الفرع الرئيسي:** Settings ← Branches ← Rule على `main`: اشترط Pull Request وفحص `analyze-and-test`.
6. **أول إصدار للمتجر:** `shorebird release android --flutter-version=latest` ثم ارفع ملف `.aab` لـ Google Play. (لـ iOS: `shorebird release ios` وهو يحتاج Mac وشهادات Apple؛ سنضيف خطوة iOS في CI عند أول إصدار iOS.) **التحديثات تعمل فقط على نسخة مبنية بهذا الأمر.**
7. **السيرفر:** أضف في `.env` للـ Backend: `GITHUB_TOKEN` (Fine-grained، لهذا المستودع فقط) و`GITHUB_REPO` و`GITHUB_BRANCH`.

## الاستخدام اليومي (من المساعد الإداري)
- «عايز الطالب يشوف عداد أيام متتالية للمذاكرة» ← يفتح طلب تعديل.
- بعد دقائق: «إيه حالة التعديلات؟» ← يعرض الطلب وحالة الفحص.
- «اعتمد التعديل رقم 3» ← نافذة تأكيد ← «انشره تجريبي» ← افتح التطبيق بحسابك مرتين وجرّب.
- لو سليم: «انشره لكل الطلاب» ← تأكيد.
- لو ظهر خطأ بعد النشر: Shorebird Console ← Rollback للتحديث، فيرجع الجميع للنسخة السابقة.

## تنبيهات صريحة
- الكود يكتبه ذكاء اصطناعي وقد يخطئ. الفحص الآلي يلتقط الأخطاء الفاضحة فقط، ولذلك **التجربة على هاتفك قبل النشر للطلاب خطوة إلزامية** (والمساعد لن ينشر للطلاب قبل نشر تجريبي ناجح).
- التكاليف: استهلاك Anthropic API لكل طلب تعديل، ودقائق GitHub Actions، وحدود خطة Shorebird المجانية.
- الأفضل للتغييرات الشكلية (نصوص، ألوان، ترتيب أقسام) استخدام «تصميم الشاشات» لأنه فوري وأأمن من تعديل الكود.
