import 'package:flutter/material.dart';
import 'api.dart';

Color _c(dynamic v, Color fallback) {
  if (v is String && RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(v)) {
    return Color(int.parse('FF${v.substring(1)}', radix: 16));
  }
  return fallback;
}

const _defaults = <String, dynamic>{
  'primary': '#4F46E5', 'secondary': '#06B6D4', 'background': '#0F172A',
  'surface': '#1E293B', 'text': '#F8FAFC', 'backgroundImageUrl': null, 'darkMode': true,
};

class ThemeService {
  static final config = ValueNotifier<Map<String, dynamic>>(_defaults);

  static Future<void> load() async {
    try {
      config.value = {..._defaults, ...await Api.getTheme()};
    } catch (_) {/* نستخدم الافتراضي لو السيرفر غير متاح */}
  }

  static ThemeData build(Map<String, dynamic> t) {
    final dark = t['darkMode'] == true;
    final primary = _c(t['primary'], const Color(0xFF4F46E5));
    final bg = _c(t['background'], const Color(0xFF0F172A));
    final surface = _c(t['surface'], const Color(0xFF1E293B));
    final text = _c(t['text'], const Color(0xFFF8FAFC));
    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        brightness: dark ? Brightness.dark : Brightness.light,
        primary: primary,
        secondary: _c(t['secondary'], const Color(0xFF06B6D4)),
        surface: surface,
        onSurface: text,
      ),
      textTheme: ThemeData(brightness: dark ? Brightness.dark : Brightness.light)
          .textTheme
          .apply(bodyColor: text, displayColor: text),
    );
  }
}
