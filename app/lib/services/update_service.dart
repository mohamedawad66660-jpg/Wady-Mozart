import 'package:shorebird_code_push/shorebird_code_push.dart';

/// التحديثات الفورية (Shorebird):
/// - المشرفون يستلمون النسخ التجريبية (staging) لاختبارها أولاً.
/// - الطلاب يستلمون النسخ المعتمدة (stable) فقط.
class UpdateService {
  static final _updater = ShorebirdUpdater();

  static Future<void> check({required bool isAdmin}) async {
    try {
      final track = isAdmin ? UpdateTrack.staging : UpdateTrack.stable;
      final status = await _updater.checkForUpdate(track: track);
      if (status == UpdateStatus.outdated) {
        await _updater.update(track: track); // يُطبَّق عند التشغيل التالي للتطبيق
      }
    } catch (_) {
      // في النسخ العادية (غير Shorebird) أو عند ضعف الشبكة نتجاهل بهدوء
    }
  }
}
