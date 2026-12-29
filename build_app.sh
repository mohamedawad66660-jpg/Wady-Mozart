#!/usr/bin/env bash
# بناء تطبيق مذاكرتي (أندرويد) — يتطلب Flutter مثبتاً (flutter.dev) و Android SDK
# الاستخدام:
#   SUPABASE_URL=... SUPABASE_ANON_KEY=... BACKEND_URL=https://your-backend ./build_app.sh
set -euo pipefail
: "${SUPABASE_URL:?حدد SUPABASE_URL}"; : "${SUPABASE_ANON_KEY:?حدد SUPABASE_ANON_KEY}"; : "${BACKEND_URL:?حدد BACKEND_URL}"
ROOT="$(cd "$(dirname "$0")" && pwd)"; OUT="$ROOT/build_project"
rm -rf "$OUT"
flutter create "$OUT" --project-name study_app --org com.yourname --platforms android,ios
cp "$ROOT/app/pubspec.yaml" "$OUT/pubspec.yaml"
rm -rf "$OUT/lib" "$OUT/test"; cp -r "$ROOT/app/lib" "$OUT/lib"; cp -r "$ROOT/app/test" "$OUT/test"
[ -d "$ROOT/app/.github" ] && cp -r "$ROOT/app/.github" "$OUT/.github"

# --- صلاحيات أندرويد (انظر STUDY_MODE.md و LOCATION_BACKGROUND.md) ---
M="$OUT/android/app/src/main/AndroidManifest.xml"
PERMS='    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.RECORD_AUDIO"/>
    <uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS"/>
    <uses-permission android:name="android.permission.BLUETOOTH"/>
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-feature android:name="android.hardware.camera" android:required="false"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE"/>
    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION"/>
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>'
python3 - "$M" "$PERMS" <<'PY'
import sys; p,perms=sys.argv[1:]; s=open(p).read()
s=s.replace("<application", perms+"\n    <application",1); open(p,"w").write(s)
PY

# --- minSdk 24 ---
G="$OUT/android/app/build.gradle"; [ -f "$G" ] || G="$OUT/android/app/build.gradle.kts"
sed -i -E 's/minSdk(Version)?\s*=?\s*(flutter\.minSdkVersion|[0-9]+)/minSdk = 24/' "$G"

# --- تثبيت الشاشة (MainActivity) ---
KT="$(find "$OUT/android/app/src/main" -name MainActivity.kt | head -1)"
python3 - "$KT" "$ROOT/app/android_snippets/MainActivity_lock.kt.txt" <<'PY'
import sys,re; kt,sn=sys.argv[1:]; s=open(kt).read()
body="\n".join(l for l in open(sn).read().splitlines() if not l.strip().startswith("//"))
s=s.replace("import io.flutter.embedding.android.FlutterActivity","import io.flutter.embedding.android.FlutterActivity\nimport io.flutter.embedding.engine.FlutterEngine\nimport io.flutter.plugin.common.MethodChannel",1)
# قوالب Flutter الحديثة تكتب الكلاس بدون أقواس {}
s,n=re.subn(r"class MainActivity\s*:\s*FlutterActivity\(\)(\s*\{\s*\})?", lambda m: "class MainActivity : FlutterActivity() {\n"+body+"\n}", s)
if n!=1: sys.exit("تعذر إضافة كود تثبيت الشاشة إلى "+kt)
open(kt,"w").write(s)
PY

cd "$OUT"
flutter pub get
flutter analyze || true
flutter test
flutter build apk --release \
  --dart-define=SUPABASE_URL="$SUPABASE_URL" \
  --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
  --dart-define=BACKEND_URL="$BACKEND_URL"
echo "تم: $OUT/build/app/outputs/flutter-apk/app-release.apk"
