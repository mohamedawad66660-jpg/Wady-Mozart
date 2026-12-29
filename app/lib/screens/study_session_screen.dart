import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api.dart';
import '../services/focus_analyzer.dart';
import '../services/focus_tracker.dart';
import '../services/presence_service.dart';
import '../services/study_lock.dart';
import '../widgets/tutor_avatar.dart';

class StudySessionScreen extends StatefulWidget {
  final int plannedMinutes;
  const StudySessionScreen({super.key, required this.plannedMinutes});
  @override
  State<StudySessionScreen> createState() => _StudySessionScreenState();
}

class _StudySessionScreenState extends State<StudySessionScreen> with WidgetsBindingObserver {
  final _analyzer = FocusAnalyzer();
  final _tracker = FocusTracker();
  late final DateTime _start;
  Timer? _tick;
  Duration _elapsed = Duration.zero;

  String? _startCheck, _midCheck;
  bool _startDone = false, _midDone = false, _finished = false, _cameraFailed = false;

  int _leftCount = 0, _leftSeconds = 0;
  DateTime? _leftAt;
  String? _banner;
  Timer? _bannerTimer;

  int get _plannedSecs => widget.plannedMinutes * 60;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start = DateTime.now();
    _analyzer.onSample = _onSample;
    _boot();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  Future<void> _boot() async {
    await StudyLock.enter();
    Api.me().then(PresenceService.maybeAutoStart).catchError((_) {});
    final ok = await _analyzer.start();
    if (!ok && mounted) {
      setState(() => _cameraFailed = true);
      _showBanner('تعذر تشغيل الكاميرا. لن يُقاس التركيز في هذه الجلسة.');
    }
  }

  void _onSample(FocusKind k) {
    if (!mounted || _finished) return;
    final newAlert = _tracker.add(k);
    if (newAlert) {
      HapticFeedback.heavyImpact();
      _showBanner(k == FocusKind.eyesClosed ? 'يبدو إنك تعبان، خد نفس وكمل 💪' : 'ركّز يا بطل، ارجع لمذاكرتك 📚', seconds: 8);
    }
    setState(() {});
  }

  void _onTick() {
    if (_finished) return;
    final e = DateTime.now().difference(_start);
    setState(() => _elapsed = e);

    if (!_startDone && e.inSeconds >= 90) {
      _startDone = true;
      _startCheck = _tracker.evaluateWindow();
      _announce('بداية المذاكرة', _startCheck!);
    }
    if (!_midDone && widget.plannedMinutes >= 10 && e.inSeconds >= _plannedSecs ~/ 2) {
      _midDone = true;
      _midCheck = _tracker.evaluateWindow();
      _announce('منتصف المذاكرة', _midCheck!);
    }
    if (e.inSeconds >= _plannedSecs) _finish(early: false);
  }

  void _announce(String when, String result) {
    if (result == 'good') {
      _showBanner('✓ $when: تركيزك ممتاز، كمّل!', seconds: 6);
    } else if (result == 'weak') {
      HapticFeedback.mediumImpact();
      _showBanner('⚠️ $when: تركيزك ضعيف، شدّ حيلك.', seconds: 8);
    }
  }

  void _showBanner(String text, {int seconds = 6}) {
    _bannerTimer?.cancel();
    setState(() => _banner = text);
    _bannerTimer = Timer(Duration(seconds: seconds), () { if (mounted) setState(() => _banner = null); });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_finished) return;
    if (state == AppLifecycleState.paused) {
      _leftAt ??= DateTime.now();
      _analyzer.stop();
    } else if (state == AppLifecycleState.resumed && _leftAt != null) {
      final secs = DateTime.now().difference(_leftAt!).inSeconds;
      _leftAt = null;
      _leftCount++;
      _leftSeconds += secs;
      _showBanner('غادرت التطبيق $secs ثانية. ارجع لتركيزك 📚', seconds: 8);
      HapticFeedback.mediumImpact();
      if (!_cameraFailed) _analyzer.start();
    }
  }

  Future<void> _finish({required bool early}) async {
    if (_finished) return;
    _finished = true;
    _tick?.cancel();
    _bannerTimer?.cancel();
    final secs = DateTime.now().difference(_start).inSeconds.clamp(0, 14400);
    await _analyzer.dispose();
    await StudyLock.exit();

    final body = {
      'planned_minutes': widget.plannedMinutes,
      'actual_seconds': secs,
      'focus_percent': _tracker.percent,
      'away_count': _tracker.awayEpisodes,
      'left_app_count': _leftCount,
      'left_app_seconds': _leftSeconds.clamp(0, 14400),
      'ended_early': early,
      'start_check': _startCheck,
      'mid_check': _midCheck,
    };
    final saved = await Api.postStudySession(body);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: Text(early ? 'تم إنهاء الجلسة' : 'أحسنت! انتهت الجلسة 🎉'),
        content: Text(
          'المدة: ${(secs / 60).round()} دقيقة\n'
          '${_cameraFailed ? 'التركيز: لم يُقَس (الكاميرا لم تعمل)' : 'التركيز: ${_tracker.percent}%'}\n'
          'مرات فقدان التركيز: ${_tracker.awayEpisodes}\n'
          'مرات الخروج من التطبيق: $_leftCount\n'
          '${saved ? '' : '\nتعذر حفظ النتيجة على السيرفر.'}',
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('تم'))],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _confirmEnd() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إنهاء المذاكرة؟'),
        content: const Text('سيُسجَّل أنك أنهيت الجلسة مبكراً.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('أكمل المذاكرة')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إنهاء')),
        ],
      ),
    );
    if (ok == true) _finish(early: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _bannerTimer?.cancel();
    if (!_finished) {
      _analyzer.dispose();
      StudyLock.exit();
    }
    super.dispose();
  }

  String _fmt(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final remaining = (_plannedSecs - _elapsed.inSeconds).clamp(0, _plannedSecs);
    final bad = _tracker.alertActive;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _showBanner('أنت في وضع المذاكرة. للإنهاء اضغط مطولاً على الزر بالأسفل.');
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              // علامة ثابتة: الكاميرا تعمل (لا نخفي ذلك عن الطالب)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(20)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.circle, size: 10, color: _cameraFailed ? Colors.grey : Colors.red),
                  const SizedBox(width: 8),
                  Text(_cameraFailed ? 'الكاميرا متوقفة' : 'الكاميرا تعمل لقياس التركيز (لا تُحفظ صور)', style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              const Spacer(),
              Text(_fmt(remaining), style: Theme.of(context).textTheme.displayLarge?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              LinearProgressIndicator(value: _plannedSecs == 0 ? 0 : _elapsed.inSeconds / _plannedSecs, minHeight: 8, borderRadius: BorderRadius.circular(8)),
              const SizedBox(height: 24),
              TutorAvatar(
                mood: _banner == null
                    ? (bad ? TutorMood.concerned : TutorMood.focused)
                    : (_banner!.contains('تعبان') ? TutorMood.sleepy : (bad ? TutorMood.concerned : TutorMood.happy)),
                speech: _banner,
              ),
              const Spacer(),
              GestureDetector(
                onLongPress: _confirmEnd,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(border: Border.all(color: cs.outline), borderRadius: BorderRadius.circular(12)),
                  child: const Text('اضغط مطولاً لإنهاء المذاكرة', textAlign: TextAlign.center),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
