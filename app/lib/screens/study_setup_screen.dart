import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/api.dart';
import 'study_session_screen.dart';

class StudySetupScreen extends StatefulWidget {
  const StudySetupScreen({super.key});
  @override
  State<StudySetupScreen> createState() => _StudySetupScreenState();
}

class _StudySetupScreenState extends State<StudySetupScreen> {
  int _minutes = 25;
  bool _busy = false;
  String? _msg;

  Future<bool> _ensureConsent(Map<String, dynamic> me) async {
    if (me['camera_consent_at'] != null) return true;
    bool agreed = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('الكاميرا في وضع المذاكرة'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text(
                'يستخدم وضع المذاكرة الكاميرا الأمامية لتقدير تركيزك (هل وجهك أمام الشاشة وهل تنظر للدراسة).\n\n'
                '• لن تُعرض صورتك ولن يُسجَّل فيديو ولن تُحفظ أو تُرسل أي صور.\n'
                '• التحليل يتم على هاتفك فقط، ويُرسل للتطبيق رقم التركيز ومدة الجلسة وعدد مرات الخروج من التطبيق.\n'
                '• تظهر لك علامة «الكاميرا تعمل» طوال الجلسة، والكاميرا لا تعمل خارج وضع المذاكرة.\n'
                '• التقدير تقريبي وقد يخطئ.\n'
                '• إن كان عمرك أقل من 18 سنة فلازم موافقة ولي أمرك.',
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: agreed,
                onChanged: (v) => setS(() => agreed = v ?? false),
                title: const Text('قرأت ما سبق وأوافق (أو حصلت على موافقة ولي أمري)'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لا أوافق')),
            FilledButton(onPressed: agreed ? () => Navigator.pop(ctx, true) : null, child: const Text('موافق')),
          ],
        ),
      ),
    );
    if (ok != true) return false;
    return Api.giveCameraConsent();
  }

  Future<void> _start() async {
    setState(() { _busy = true; _msg = null; });
    try {
      final me = await Api.me();
      if (!await _ensureConsent(me)) {
        setState(() => _msg = 'لا يمكن بدء وضع المذاكرة بدون الموافقة على استخدام الكاميرا.');
        return;
      }
      final cam = await Permission.camera.request();
      if (!cam.isGranted) {
        setState(() => _msg = cam.isPermanentlyDenied
            ? 'الكاميرا مغلقة. فعّلها من إعدادات الهاتف ثم ارجع.'
            : 'وضع المذاكرة يحتاج إذن الكاميرا.');
        if (cam.isPermanentlyDenied) await openAppSettings();
        return;
      }
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => StudySessionScreen(plannedMinutes: _minutes)));
    } catch (_) {
      setState(() => _msg = 'تعذر بدء الجلسة، تأكد من الاتصال وحاول مجدداً.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('وضع المذاكرة')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('اختر مدة الجلسة', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final m in [25, 45, 60, 90])
              ChoiceChip(label: Text('$m دقيقة'), selected: _minutes == m, onSelected: (_) => setState(() => _minutes = m)),
          ]),
          const SizedBox(height: 24),
          const Text('أثناء الجلسة: الكاميرا تعمل لقياس التركيز بدون عرض صورتك، والشاشة تبقى مضاءة، '
              'ويُسجَّل خروجك من التطبيق. سيتم تنبيهك لو فقدت تركيزك.'),
          const Spacer(),
          if (_msg != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_msg!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          SizedBox(
            width: double.infinity, height: 52,
            child: FilledButton.icon(
              onPressed: _busy ? null : _start,
              icon: const Icon(Icons.play_arrow_rounded),
              label: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('ابدأ المذاكرة'),
            ),
          ),
        ]),
      ),
    );
  }
}
