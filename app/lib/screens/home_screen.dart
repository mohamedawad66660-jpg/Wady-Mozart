import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../sdui.dart';
import '../services/api.dart';
import '../services/screen_service.dart';
import '../services/presence_service.dart';
import '../services/update_service.dart';
import '../services/onboarding_logic.dart';
import 'onboarding_screen.dart';
import 'admin_screen.dart';
import 'page_screen.dart';
import 'plan_screen.dart';
import 'redeem_screen.dart';
import 'shop_screen.dart';
import 'study_setup_screen.dart';
import 'voice_screen.dart';

/// تصميم احتياطي لو تعذر جلب التصميم من السيرفر
const _defaultHome = r'''
{"type":"column","spacing":16,"padding":24,"children":[
{"type":"text","text":"أهلاً {{name}} 👋","size":26,"weight":"bold"},
{"type":"text","text":"{{role}}","size":14,"color":"secondary"},
{"type":"card","action":{"type":"navigate","screen":"voice"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"mic","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"تحدث مع معلمك الذكي","weight":"bold","size":18},{"type":"text","text":"محادثة صوتية مباشرة","size":13}]}]}]},
{"type":"card","action":{"type":"navigate","screen":"study"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"timer","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"وضع المذاكرة","weight":"bold","size":18},{"type":"text","text":"جلسة مذاكرة مع قياس التركيز","size":13}]}]}]},
{"type":"card","action":{"type":"navigate","screen":"plan"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"book","size":36,"color":"secondary"},{"type":"column","children":[{"type":"text","text":"جدول المذاكرة","weight":"bold","size":18},{"type":"text","text":"أيامك وأوقاتك ومكان مذاكرتك","size":13}]}]}]},
{"type":"card","action":{"type":"navigate","screen":"shop"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"key","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"شحن الحساب","weight":"bold","size":18},{"type":"text","text":"اشحن من فوري وفعّل المعلم الذكي","size":13}]}]}]},
{"type":"card","action":{"type":"navigate","screen":"redeem"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"key","size":36,"color":"secondary"},{"type":"column","children":[{"type":"text","text":"عندك كود هدية؟","weight":"bold","size":18},{"type":"text","text":"أدخل الكود لتفعيل حسابك","size":13}]}]}]},
{"type":"card","visibleFor":["admin","super_admin"],"action":{"type":"navigate","screen":"admin"},"children":[{"type":"row","spacing":12,"children":[{"type":"icon","name":"admin","size":36,"color":"primary"},{"type":"column","children":[{"type":"text","text":"المساعد الإداري","weight":"bold","size":18},{"type":"text","text":"غيّر التطبيق وأدر المستخدمين","size":13}]}]}]}
]}
''';

const roleNames = {'super_admin': 'المالك / المشرف العام', 'admin': 'مشرف', 'student': 'طالب'};

void handleAction(BuildContext context, Map<String, dynamic>? a, String role) {
  if (a == null) return;
  if (a['type'] == 'logout') {
    Supabase.instance.client.auth.signOut();
    return;
  }
  if (a['type'] != 'navigate') return;
  Widget? target;
  switch (a['screen']) {
    case 'voice': target = const VoiceScreen(); break;
    case 'redeem': target = const RedeemScreen(); break;
    case 'shop': target = const ShopScreen(); break;
    case 'study': target = const StudySetupScreen(); break;
    case 'plan': target = const PlanScreen(); break;
    case 'admin':
      if (role == 'admin' || role == 'super_admin') target = const AdminScreen();
      break;
    case 'page':
      if (a['pageId'] is String) target = PageScreen(pageId: a['pageId']);
      break;
  }
  if (target != null) Navigator.push(context, MaterialPageRoute(builder: (_) => target!));
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? _me;
  Map<String, dynamic>? _layout;
  bool _loading = true, _failed = false, _onboard = false;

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
      final perms = await PermState.read();
      final onboard = needsOnboarding(
        role: (me['role'] ?? 'student') as String,
        hasCameraConsent: me['camera_consent_at'] != null,
        hasLocationConsent: me['location_consent_at'] != null,
        cameraGranted: perms.camera,
        locationGranted: perms.location,
        notificationsGranted: perms.notifications,
      );
      if (onboard) {
        if (mounted) setState(() { _me = me; _onboard = true; _loading = false; _failed = false; });
        return;
      }
      UpdateService.check(isAdmin: me['role'] == 'admin' || me['role'] == 'super_admin');
      PresenceService.maybeAutoStart(me);
      Map<String, dynamic> layout;
      try {
        layout = await Api.getScreen('home');
      } catch (_) {
        layout = jsonDecode(_defaultHome) as Map<String, dynamic>;
      }
      if (mounted) setState(() { _me = me; _layout = layout; _onboard = false; _loading = false; _failed = false; });
    } catch (_) {
      if (mounted) setState(() { _loading = false; _failed = true; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = (_me?['role'] ?? 'student') as String;
    if (_onboard) {
      return OnboardingScreen(onDone: () { setState(() { _onboard = false; _loading = true; }); _load(); });
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('مذاكرتي'),
        actions: [
          // مدخل ثابت للمدير حتى لو حُذف زر المساعد من التصميم
          if (role == 'admin' || role == 'super_admin')
            IconButton(
              tooltip: 'المساعد الإداري',
              icon: const Icon(Icons.admin_panel_settings_rounded),
              onPressed: () => handleAction(context, {'type': 'navigate', 'screen': 'admin'}, role),
            ),
          IconButton(
            tooltip: 'تسجيل الخروج',
            icon: const Icon(Icons.logout),
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _failed
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('تعذر الاتصال بالسيرفر'),
                    TextButton(onPressed: () { setState(() => _loading = true); _load(); }, child: const Text('إعادة المحاولة')),
                  ]),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Sdui.build(
                      context,
                      _layout,
                      SduiContext(
                        role: role,
                        vars: {
                          'name': ((_me!['name'] as String?)?.isNotEmpty == true ? _me!['name'] : _me!['email']).toString(),
                          'role': roleNames[role] ?? '',
                        },
                        onAction: (a) => handleAction(context, a, role),
                      ),
                    ),
                  ),
                ),
    );
  }
}
