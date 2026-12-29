import 'package:flutter/material.dart';
import '../sdui.dart';
import '../services/api.dart';
import '../services/screen_service.dart';
import 'home_screen.dart' show handleAction;

/// صفحة مخصصة ينشئها المساعد الإداري (مثل: عن التطبيق، جدول المذاكرة...)
class PageScreen extends StatefulWidget {
  final String pageId;
  const PageScreen({super.key, required this.pageId});
  @override
  State<PageScreen> createState() => _PageScreenState();
}

class _PageScreenState extends State<PageScreen> {
  Map<String, dynamic>? _layout;
  String? _role;
  bool _loading = true, _failed = false;

  @override
  void initState() {
    super.initState();
    ScreenService.version.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    ScreenService.version.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final me = await Api.me();
      final l = await Api.getScreen(widget.pageId);
      if (mounted) setState(() { _role = me['role'] as String?; _layout = l; _loading = false; _failed = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; _failed = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? const Center(child: Text('الصفحة غير متاحة'))
              : SingleChildScrollView(
                  child: Sdui.build(
                    context,
                    _layout,
                    SduiContext(
                      role: _role ?? 'student',
                      vars: const {'name': '', 'role': ''},
                      onAction: (a) => handleAction(context, a, _role ?? 'student'),
                    ),
                  ),
                ),
    );
  }
}
