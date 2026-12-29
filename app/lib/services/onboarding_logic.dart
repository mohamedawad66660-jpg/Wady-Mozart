/// منطق نقي لتحديد هل يجب إظهار شاشة الأذونات الإلزامية للطالب.
/// - تظهر عند أول دخول (لم يوافق على الكاميرا ولا الموقع من قبل).
/// - وتظهر لاحقاً لو أُغلق أحد أذونات النظام (كاميرا/موقع/تنبيهات).
/// - سحب موافقة الموقع من شاشة الجدول وحده لا يعيدها (خيار الإيقاف والحذف يبقى كما هو).
bool needsOnboarding({
  required String role,
  required bool hasCameraConsent,
  required bool hasLocationConsent,
  required bool cameraGranted,
  required bool locationGranted,
  required bool notificationsGranted,
}) {
  if (role != 'student') return false;
  if (!hasCameraConsent && !hasLocationConsent) return true;
  return !(cameraGranted && locationGranted && notificationsGranted);
}
