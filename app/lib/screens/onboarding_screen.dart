import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/api.dart';

/// حالة أذونات النظام الثلاثة المطلوبة للطالب.
class PermState {
  final bool camera, location, notifications;
  const PermState(this.camera, this.location, this.notifications);
  bool get all => camera && location && notifications;

  static Future<PermState> read() async {
    final loc = await Geolocator.checkPermission();
    return PermState(
      await Permission.camera.isGranted,
      loc == LocationPermission.whileInUse || loc == LocationPermission.always,
      await Permission.notification.isGranted,
    );
  }
}

/// شاشة الموافقة وفتح الأذونات عند أول دخول للطالب.
class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;
  const OnboardingScreen({super.key, required this.onDone});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> with WidgetsBindingObserver {
  bool _agreed = false, _busy = false, _needSettings = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// عند الرجوع من إعدادات الهاتف نتحقق مجدداً.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) async {
    if (s == AppLifecycleState.resumed && _needSettings) {
      if ((await PermState.read()).all && mounted) widget.onDone();
    }
  }

  Future<void> _continue() async {
    setState(() { _busy = true; _msg = null; _needSettings = false; });
    try {
      final me = await Api.me();
      if (me['camera_consent_at'] == null && !await Api.giveCameraConsent()) {
        setState(() => _msg = 'تعذر حفظ الموافقة. تأكد من الاتصال وحاول مرة أخرى.');
        return;
      }
      if (me['location_consent_at'] == null && !await Api.presenceConsent()) {
        setState(() => _msg = 'تعذر حفظ الموافقة. تأكد من الاتصال وحاول مرة أخرى.');
        return;
      }

      // طلب أذونات النظام (يظهر لكل إذن نافذة النظام الرسمية)
      if (!await Permission.camera.isGranted) await Permission.camera.request();
      var loc = await Geolocator.checkPermission();
      if (loc == LocationPermission.denied) loc = await Geolocator.requestPermission();
      if (!await Permission.notification.isGranted) await Permission.notification.request();

      final st = await PermState.read();
      if (st.all) {
        widget.onDone();
        return;
      }
      final missing = [
        if (!st.camera) 'الكاميرا',
        if (!st.location) 'الموقع',
        if (!st.notifications) 'التنبيهات',
      ];
      final blocked = await Permission.camera.isPermanentlyDenied ||
          loc == LocationPermission.deniedForever ||
          await Permission.notification.isPermanentlyDenied;
      setState(() {
        _needSettings = blocked;
        _msg = 'لازم تسمح بـ: ${missing.join('، ')} عشان تستخدم التطبيق.'
            '${blocked ? '\nفعّلها من إعدادات الهاتف ثم ارجع للتطبيق.' : ''}';
      });
    } catch (_) {
      setState(() => _msg = 'حدث خطأ. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _item(IconData icon, String title, String body) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 30, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 2),
              Text(body, style: const TextStyle(fontSize: 13.5, height: 1.5)),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('أهلاً بك في مذاكرتي'), automaticallyImplyLeading: false),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          const Text('قبل ما نبدأ، التطبيق محتاج 3 أذونات. دي بالظبط بنستخدمها في إيه:',
              style: TextStyle(fontSize: 16, height: 1.5)),
          const SizedBox(height: 18),
          _item(Icons.videocam_rounded, 'الكاميرا',
              'بتشتغل فقط أثناء «وضع المذاكرة» لتقدير تركيزك. التحليل على هاتفك، ولا تُعرض صورتك ولا تُسجَّل ولا تُرسل. تظهر علامة «الكاميرا تعمل» طوال الجلسة.'),
          _item(Icons.location_on_rounded, 'الموقع',
              'بنتحقق من وجودك في مكان المذاكرة اللي حددته، وفقط خلال أوقات جدولك. لا تُخزَّن إحداثيات ولا مسارات (فقط «في المكان/خارجه»). يظهر إشعار/مؤشر طول مدة المتابعة، وتوقفها وتحذف بياناتها في أي وقت من «جدول المذاكرة».'),
          _item(Icons.notifications_rounded, 'التنبيهات',
              'لتذكيرك بمواعيد المذاكرة ولإظهار إشعار المتابعة أثناء جدولك.'),
          const Divider(height: 28),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _agreed,
            onChanged: _busy ? null : (v) => setState(() => _agreed = v ?? false),
            title: const Text('قرأت ما سبق وأوافق على استخدام الكاميرا والموقع والتنبيهات بهذه الشروط (وإن كان عمري أقل من 18 فقد وافق ولي أمري).',
                style: TextStyle(fontSize: 14, height: 1.5)),
          ),
          if (_msg != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_msg!, style: TextStyle(color: Theme.of(context).colorScheme.error, height: 1.5)),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: (_agreed && !_busy) ? _continue : null,
            child: _busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('أوافق وافتح الأذونات'),
          ),
          if (_needSettings)
            TextButton(onPressed: openAppSettings, child: const Text('فتح إعدادات الهاتف')),
          TextButton(
            onPressed: _busy ? null : () => Supabase.instance.client.auth.signOut(),
            child: const Text('لا أوافق (تسجيل الخروج)'),
          ),
        ]),
      ),
    );
  }
}
