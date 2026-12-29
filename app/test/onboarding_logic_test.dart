import 'package:flutter_test/flutter_test.dart';
import 'package:study_app/services/onboarding_logic.dart';

bool n({String role = 'student', bool cc = true, bool lc = true, bool cam = true, bool loc = true, bool notif = true}) =>
    needsOnboarding(
      role: role, hasCameraConsent: cc, hasLocationConsent: lc,
      cameraGranted: cam, locationGranted: loc, notificationsGranted: notif,
    );

void main() {
  test('first login shows onboarding', () => expect(n(cc: false, lc: false, cam: false, loc: false, notif: false), true));
  test('all done -> no onboarding', () => expect(n(), false));
  test('missing any OS permission -> onboarding', () {
    expect(n(cam: false), true);
    expect(n(loc: false), true);
    expect(n(notif: false), true);
  });
  test('revoking only location consent does not re-trigger', () => expect(n(lc: false), false));
  test('admins are never forced', () => expect(n(role: 'admin', cc: false, lc: false, cam: false), false));
}
