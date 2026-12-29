import 'package:flutter_test/flutter_test.dart';
import 'package:study_app/services/focus_tracker.dart';

void main() {
  test('percent counts focused samples', () {
    final t = FocusTracker();
    for (var i = 0; i < 8; i++) { t.add(FocusKind.focused); }
    for (var i = 0; i < 2; i++) { t.add(FocusKind.away); }
    expect(t.percent, 80);
  });

  test('alert fires once after a long distraction, then re-arms after recovery', () {
    final t = FocusTracker(alertAfter: 3, recoverAfter: 2);
    expect(t.add(FocusKind.absent), false);
    expect(t.add(FocusKind.absent), false);
    expect(t.add(FocusKind.absent), true);
    expect(t.add(FocusKind.absent), false);
    expect(t.awayEpisodes, 1);
    t.add(FocusKind.focused);
    t.add(FocusKind.focused);
    expect(t.alertActive, false);
    t.add(FocusKind.away);
    t.add(FocusKind.away);
    expect(t.add(FocusKind.away), true);
    expect(t.awayEpisodes, 2);
  });

  test('window evaluation', () {
    final t = FocusTracker();
    for (var i = 0; i < 9; i++) { t.add(FocusKind.focused); }
    expect(t.evaluateWindow(), 'none');
    for (var i = 0; i < 10; i++) { t.add(i < 8 ? FocusKind.focused : FocusKind.away); }
    expect(t.evaluateWindow(), 'good');
    for (var i = 0; i < 10; i++) { t.add(i < 3 ? FocusKind.focused : FocusKind.away); }
    expect(t.evaluateWindow(), 'weak');
  });
}
