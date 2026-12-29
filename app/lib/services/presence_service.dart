import 'dart:async';
import 'dart:io' show Platform;
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'api.dart';
import 'plan_logic.dart';

/// متابعة التواجد في مكان المذاكرة خلال أوقات الجدول فقط.
/// - تبدأ بعد موافقة الطالب وهو داخل التطبيق (لا تحتاج إذن «الموقع دائماً»).
/// - تستمر في الخلفية وعند قفل الشاشة (أندرويد: خدمة بإشعار ظاهر، iOS: مؤشر الموقع).
/// - تتوقف تلقائياً بانتهاء نافذة الجدول.
/// - لا تُرسل إحداثيات: فقط (هل هو في المكان؟) وتقريب المسافة.
class PresenceService {
  static StreamSubscription<Position>? _sub;
  static Timer? _timer;
  static Position? _latest;
  static Map<String, dynamic>? _plan;

  static const outsideWindow = 'outside_window';
  static bool get active => _sub != null;

  static Future<String?> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return 'شغّل خدمة الموقع (GPS) في الهاتف.';
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.deniedForever) return 'صلاحية الموقع مغلقة. فعّلها من إعدادات الهاتف.';
    if (p == LocationPermission.denied) return 'التطبيق يحتاج صلاحية الموقع (أثناء استخدام التطبيق).';
    return null;
  }

  /// يُستدعى عند فتح التطبيق: يبدأ المتابعة فقط لو الطالب موافق ونحن داخل نافذة الجدول.
  static Future<void> maybeAutoStart(Map<String, dynamic> me) async {
    if (active || me['location_consent_at'] == null) return;
    try {
      await start();
    } catch (_) {}
  }

  /// يرجع null عند النجاح، أو [outsideWindow] لو الوقت خارج الجدول، أو رسالة خطأ.
  static Future<String?> start() async {
    if (active) return null;
    try {
      final plan = await Api.getPlan();
      if (plan['place_lat'] == null || plan['place_lng'] == null) return 'حدد مكان المذاكرة أولاً.';
      if (activeWindow(parseWindows(plan['windows']), DateTime.now()) == null) return outsideWindow;
      final err = await ensurePermission();
      if (err != null) return err;
      if (Platform.isAndroid) await Permission.notification.request(); // لإظهار إشعار الخدمة (أندرويد 13+)

      _plan = plan;
      final LocationSettings settings = Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.medium,
              distanceFilter: 25,
              intervalDuration: const Duration(minutes: 2),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'متابعة وقت المذاكرة',
                notificationText: 'يتحقق التطبيق من تواجدك في مكان المذاكرة خلال جدولك فقط.',
                enableWakeLock: true,
              ),
            )
          : Platform.isIOS
              ? AppleSettings(
                  accuracy: LocationAccuracy.medium,
                  distanceFilter: 25,
                  pauseLocationUpdatesAutomatically: true,
                  activityType: ActivityType.other,
                  allowBackgroundLocationUpdates: true,
                  showBackgroundLocationIndicator: true,
                )
              : const LocationSettings(accuracy: LocationAccuracy.medium, distanceFilter: 25);

      _sub = Geolocator.getPositionStream(locationSettings: settings).listen((p) => _latest = p, onError: (_) {});
      await _tick();
      _timer = Timer.periodic(const Duration(minutes: 5), (_) => _tick());
      return null;
    } catch (_) {
      await stop();
      return 'تعذر تشغيل المتابعة.';
    }
  }

  static Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    await _sub?.cancel();
    _sub = null;
    _latest = null;
    _plan = null;
  }

  static Future<void> _tick() async {
    final plan = _plan;
    if (plan == null) return;
    // انتهت النافذة: نوقف المتابعة تلقائياً
    if (activeWindow(parseWindows(plan['windows']), DateTime.now()) == null) {
      await stop();
      return;
    }
    Position? pos = _latest;
    if (pos == null) {
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)),
        );
        _latest = pos;
      } catch (_) {
        return;
      }
    }
    if (pos.accuracy > 200) return; // قراءة غير موثوقة
    final lat = (plan['place_lat'] as num).toDouble();
    final lng = (plan['place_lng'] as num).toDouble();
    final radius = (plan['place_radius_m'] as num?)?.toDouble() ?? 150;
    final d = Geolocator.distanceBetween(pos.latitude, pos.longitude, lat, lng);
    await Api.postCheckin({
      'at_place': d <= radius,
      'distance_m': roundDistance(d),
      'accuracy_m': pos.accuracy.round(),
      'in_window': true,
    });
  }
}
