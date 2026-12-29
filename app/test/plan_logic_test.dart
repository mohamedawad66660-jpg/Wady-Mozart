import 'package:flutter_test/flutter_test.dart';
import 'package:study_app/services/plan_logic.dart';

void main() {
  final ws = parseWindows([
    {'day': 1, 'start': '16:00', 'end': '18:00'}, // الاثنين
    {'day': 3, 'start': '09:30', 'end': '10:00'},
    {'day': 99, 'start': 'x'}, // يُتجاهل
  ]);

  test('invalid windows are dropped', () => expect(ws.length, 2));

  test('active only inside the window on the right day', () {
    final mon = DateTime(2026, 12, 14); // Monday
    expect(mon.weekday, 1);
    expect(activeWindow(ws, mon.add(const Duration(hours: 16))), isNotNull);
    expect(activeWindow(ws, mon.add(const Duration(hours: 17, minutes: 59))), isNotNull);
    expect(activeWindow(ws, mon.add(const Duration(hours: 18))), isNull); // النهاية غير شاملة
    expect(activeWindow(ws, mon.add(const Duration(hours: 15, minutes: 59))), isNull);
    final tue = DateTime(2026, 12, 15, 17);
    expect(activeWindow(ws, tue), isNull);
  });

  test('distance rounding', () {
    expect(roundDistance(24), 0);
    expect(roundDistance(26), 50);
    expect(roundDistance(149), 150);
  });

  test('format minutes', () => expect(fmtMinutes(9 * 60 + 5), '09:05'));
}
