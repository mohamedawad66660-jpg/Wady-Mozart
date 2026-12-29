/// منطق نقي (بدون اعتماد على أي إضافة) لجدول المذاكرة، ليسهل اختباره.
class StudyWindow {
  final int day; // 1 = الاثنين ... 7 = الأحد (نفس DateTime.weekday)
  final int startMin;
  final int endMin;
  const StudyWindow(this.day, this.startMin, this.endMin);

  static int _min(String s) {
    final p = s.split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  static StudyWindow? tryParse(dynamic j) {
    try {
      if (j is! Map) return null;
      final d = (j['day'] as num).toInt();
      return StudyWindow(d, _min(j['start'] as String), _min(j['end'] as String));
    } catch (_) {
      return null;
    }
  }
}

List<StudyWindow> parseWindows(dynamic raw) {
  if (raw is! List) return const [];
  return raw.map(StudyWindow.tryParse).whereType<StudyWindow>().toList();
}

/// النافذة النشطة الآن (أو null لو الوقت خارج الجدول).
StudyWindow? activeWindow(List<StudyWindow> ws, DateTime now) {
  final m = now.hour * 60 + now.minute;
  for (final w in ws) {
    if (w.day == now.weekday && m >= w.startMin && m < w.endMin) return w;
  }
  return null;
}

/// تقريب المسافة لأقرب 50 متراً (لا نرسل قيماً دقيقة).
int roundDistance(double meters) => (meters / 50).round() * 50;

String fmtMinutes(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
