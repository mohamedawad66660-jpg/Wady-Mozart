/// منطق قياس التركيز (بدون أي اعتماد على الكاميرا ليسهل اختباره).
enum FocusKind { focused, away, absent, eyesClosed }

class FocusTracker {
  /// عدد العينات المتصلة غير المركزة قبل التنبيه (عينة كل ثانية تقريباً)
  final int alertAfter;
  /// عدد العينات المركزة المتصلة لإعادة تفعيل التنبيه
  final int recoverAfter;

  FocusTracker({this.alertAfter = 20, this.recoverAfter = 5});

  int total = 0, focused = 0;
  int windowTotal = 0, windowFocused = 0;
  int awayEpisodes = 0;
  FocusKind last = FocusKind.focused;
  bool alertActive = false;
  int _bad = 0, _good = 0;

  int get percent => total == 0 ? 0 : (focused * 100 / total).round();

  /// يضيف عينة. يرجع true لو بدأ للتو تنبيه فقدان تركيز جديد.
  bool add(FocusKind k) {
    last = k;
    total++;
    windowTotal++;
    if (k == FocusKind.focused) {
      focused++;
      windowFocused++;
      _bad = 0;
      _good++;
      if (alertActive && _good >= recoverAfter) alertActive = false;
      return false;
    }
    _good = 0;
    _bad++;
    if (_bad >= alertAfter && !alertActive) {
      alertActive = true;
      awayEpisodes++;
      return true;
    }
    return false;
  }

  /// يقيّم النافذة الحالية: good / weak / none (بيانات قليلة) ثم يصفّرها.
  String evaluateWindow({int minSamples = 10}) {
    String r;
    if (windowTotal < minSamples) {
      r = 'none';
    } else {
      r = windowFocused * 100 / windowTotal >= 70 ? 'good' : 'weak';
    }
    windowTotal = 0;
    windowFocused = 0;
    return r;
  }
}
