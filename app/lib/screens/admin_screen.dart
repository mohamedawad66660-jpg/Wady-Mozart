import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/api.dart';
import '../services/realtime_client.dart';
import '../services/theme_service.dart';
import '../services/screen_service.dart';

/// شاشة المساعد الإداري: تحدث أو اكتب، والمساعد ينفذ عبر أدوات آمنة.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _client = RealtimeClient();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _lines = <(String, String)>[]; // (user | assistant | tool, text)
  VoiceState _state = VoiceState.connecting;
  bool _muted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _client.onState = (s) { if (mounted) setState(() => _state = s); };
    _client.onTranscript = (role, text) => _add(role, text);
    _client.onFunctionCall = _onCall;
    _client.onChannelOpen = () => _client.sendJson({
          'type': 'response.create',
          'response': {
            'instructions': 'رحّب بالمدير بجملة قصيرة، ثم اسأله: ماذا تريد أن نفعل أو نعدل اليوم؟'
          },
        });
    _start();
  }

  void _add(String role, String text) {
    if (!mounted || text.isEmpty) return;
    setState(() => _lines.add((role, text)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent + 80,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _start() async {
    try {
      final mic = await Permission.microphone.request();
      if (!mic.isGranted) {
        setState(() { _state = VoiceState.error; _error = 'يلزم السماح بالمايكروفون (أو اكتب أوامرك بعد منحه).'; });
        return;
      }
      await _client.connect(await Api.adminRealtimeKey());
    } catch (_) {
      if (mounted) setState(() { _state = VoiceState.error; _error = 'تعذر الاتصال بالمساعد. حاول مرة أخرى.'; });
    }
  }

  Future<void> _onCall(String name, String rawArgs, String callId) async {
    Map<String, dynamic> args = {};
    try { args = jsonDecode(rawArgs) as Map<String, dynamic>; } catch (_) {}

    var res = await Api.executeTool(name, args);
    if (res['needs_confirmation'] == true) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text('تأكيد الإجراء'),
          content: Text(res['summary']?.toString() ?? ''),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('تأكيد')),
          ],
        ),
      );
      res = ok == true
          ? await Api.executeTool(name, args, confirmed: true)
          : {'ok': false, 'error': 'المدير رفض تنفيذ الإجراء'};
    }

    if (name == 'update_theme' && res['ok'] == true) await ThemeService.load();
    if ((name == 'update_screen' || name == 'revert_screen') && res['ok'] == true) ScreenService.version.value++;
    if (res['url'] is String) _add('tool', '🔗 ${res['url']}');
    if (res['pull_requests'] is List) {
      final prs = (res['pull_requests'] as List)
          .map((p) => '#${p['number']} ${p['title']} — فحص: ${p['ci']}\n${p['url']}')
          .join('\n\n');
      if (prs.isNotEmpty) _add('tool', prs);
    }
    if (res['codes'] is List) {
      // الأكواد تُعرض للمدير فقط ولا تُرسل للنموذج
      _add('tool', '🎁 الأكواد (اضغط مطولاً للنسخ):\n${(res['codes'] as List).join('\n')}');
      res = {...res}..remove('codes');
      res['note'] = 'الأكواد معروضة على شاشة المدير فقط، لا تنطقها.';
    }
    _add('tool', res['ok'] == true ? '✅ تم: ${_toolLabel(name)}' : '⚠️ ${_toolLabel(name)}: ${res['error'] ?? 'لم يتم'}');
    _client.sendToolResult(callId, res);
  }

  String _toolLabel(String n) => const {
        'update_theme': 'تغيير التصميم',
        'get_theme': 'قراءة التصميم',
        'list_users': 'عرض المستخدمين',
        'get_stats': 'الإحصائيات',
        'set_user_role': 'تغيير دور مستخدم',
        'list_screens': 'عرض الشاشات',
        'get_screen': 'قراءة تصميم شاشة',
        'update_screen': 'تعديل تصميم شاشة',
        'revert_screen': 'التراجع عن تعديل',
        'create_codes': 'إنشاء أكواد هدية',
        'list_codes': 'عرض الأكواد',
        'revoke_code': 'إلغاء كود',
        'request_code_change': 'طلب تعديل في الكود',
        'list_code_changes': 'عرض تعديلات الكود',
        'merge_code_change': 'اعتماد تعديل الكود',
        'publish_update': 'نشر التحديث',
        'get_update_status': 'حالة النشر',
        'study_report': 'تقرير المذاكرة',
        'presence_report': 'تقرير التواجد',
      }[n] ?? n;

  void _send() {
    final t = _input.text.trim();
    if (t.isEmpty || _state == VoiceState.error) return;
    _input.clear();
    _add('user', t);
    _client.sendText(t);
  }

  @override
  void dispose() {
    _client.close();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final status = switch (_state) {
      VoiceState.connecting => 'جاري الاتصال...',
      VoiceState.listening => 'أسمعك',
      VoiceState.thinking => 'بفكر...',
      VoiceState.speaking => 'المساعد يتحدث',
      VoiceState.error => _error ?? 'حدث خطأ',
      VoiceState.closed => 'انتهت الجلسة',
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('المساعد الإداري'),
        actions: [
          IconButton(
            tooltip: _muted ? 'تشغيل المايك' : 'كتم المايك',
            icon: Icon(_muted ? Icons.mic_off : Icons.mic),
            onPressed: _state == VoiceState.error ? null : () { setState(() => _muted = !_muted); _client.setMuted(_muted); },
          ),
          if (_state == VoiceState.error)
            IconButton(icon: const Icon(Icons.refresh), onPressed: () { setState(() { _state = VoiceState.connecting; _error = null; }); _start(); }),
        ],
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(padding: const EdgeInsets.all(8), child: Text(status, style: Theme.of(context).textTheme.labelLarge)),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _lines.length,
              itemBuilder: (_, i) {
                final (role, text) = _lines[i];
                if (role == 'tool') {
                  return Center(child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: SelectableText(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall)));
                }
                final me = role == 'user';
                return Align(
                  alignment: me ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    padding: const EdgeInsets.all(12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                    decoration: BoxDecoration(color: me ? cs.primary.withOpacity(0.25) : cs.surface, borderRadius: BorderRadius.circular(14)),
                    child: Text(text),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'اكتب أمرك هنا أو تحدث بالصوت...', border: OutlineInputBorder()),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ]),
      ),
    );
  }
}
