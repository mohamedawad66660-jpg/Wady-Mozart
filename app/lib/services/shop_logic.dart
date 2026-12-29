/// أرقام الموبايل المصرية: 11 رقماً تبدأ بـ 010 أو 011 أو 012 أو 015.
bool isValidEgMobile(String s) => RegExp(r'^01[0125]\d{8}$').hasMatch(s.trim());

/// تحويل الأرقام العربية (٠-٩) إلى إنجليزية حتى يقبلها التحقق.
String normalizeDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final c in s.split('')) {
    final i = ar.indexOf(c);
    b.write(i >= 0 ? '$i' : c);
  }
  return b.toString();
}

String fmtPrice(dynamic v) {
  final n = double.tryParse('$v') ?? 0;
  return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
}
