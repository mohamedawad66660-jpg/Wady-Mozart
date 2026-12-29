import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// تثبيت وضع المذاكرة قدر الإمكان.
/// ملاحظة صادقة: لا يستطيع أي تطبيق منع الخروج بالكامل.
/// - أندرويد: تثبيت الشاشة (Screen pinning) بموافقة المستخدم، ويمكنه فكه بإيماءة.
/// - iOS: لا يوجد تثبيت للتطبيق نفسه؛ البديل «الوصول الموجّه» يفعّله ولي الأمر من إعدادات الجهاز.
class StudyLock {
  static const _ch = MethodChannel('study/lock');

  static Future<void> enter() async {
    try { await WakelockPlus.enable(); } catch (_) {}
    try { await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]); } catch (_) {}
    try { await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky); } catch (_) {}
    try { await _ch.invokeMethod('start'); } catch (_) {}
  }

  static Future<void> exit() async {
    try { await _ch.invokeMethod('stop'); } catch (_) {}
    try { await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge); } catch (_) {}
    try { await SystemChrome.setPreferredOrientations(DeviceOrientation.values); } catch (_) {}
    try { await WakelockPlus.disable(); } catch (_) {}
  }
}
