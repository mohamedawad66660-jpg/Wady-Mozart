import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../services/api.dart';
import '../services/plan_logic.dart';
import '../services/presence_service.dart';

/// جدول المذاكرة ومكانها + تفعيل/إيقاف متابعة التواجد (بقرار الطالب).
class PlanScreen extends StatefulWidget {
  const PlanScreen({super.key});
  @override
  State<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends State<PlanScreen> {
  static const _days = {1: 'الاثنين', 2: 'الثلاثاء', 3: 'الأربعاء', 4: 'الخميس', 5: 'الجمعة', 6: 'السبت', 7: 'الأحد'};

  final _windows = <Map<String, dynamic>>[];
  final _label = TextEditingController();
  double? _lat, _lng;
  double _radius = 150;
  bool _loading = true, _saving = false, _consent = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final me = await Api.me();
      final plan = await Api.getPlan();
      _windows
        ..clear()
        ..addAll(((plan['windows'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
      _lat = (plan['place_lat'] as num?)?.toDouble();
      _lng = (plan['place_lng'] as num?)?.toDouble();
      _radius = ((plan['place_radius_m'] as num?) ?? 150).toDouble();
      _label.text = (plan['place_label'] ?? '').toString();
      _consent = me['location_consent_at'] != null;
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (mounted) setState(() { _loading = false; _msg = 'تعذر تحميل الجدول.'; });
    }
  }

  String _t(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  TimeOfDay _parse(String s) => TimeOfDay(hour: int.parse(s.split(':')[0]), minute: int.parse(s.split(':')[1]));

  Future<void> _pickTime(int i, String key) async {
    final t = await showTimePicker(context: context, initialTime: _parse(_windows[i][key] as String));
    if (t != null) setState(() => _windows[i][key] = _t(t));
  }

  Future<void> _useMyLocation() async {
    final err = await PresenceService.ensurePermission();
    if (err != null) { setState(() => _msg = err); return; }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
      );
      setState(() { _lat = p.latitude; _lng = p.longitude; _msg = 'تم تحديد مكانك الحالي كمكان للمذاكرة. لا تنس الحفظ.'; });
    } catch (_) {
      setState(() => _msg = 'تعذر تحديد موقعك، حاول في مكان مفتوح.');
    }
  }

  Future<bool> _save() async {
    setState(() { _saving = true; _msg = null; });
    final ok = await Api.putPlan({
      'windows': _windows,
      'place_lat': _lat,
      'place_lng': _lng,
      'place_radius_m': _radius.round(),
      'place_label': _label.text.trim(),
    });
    if (mounted) setState(() { _saving = false; _msg = ok ? 'تم حفظ الجدول ✅' : 'تعذر الحفظ، راجع الأوقات (النهاية بعد البداية).'; });
    return ok;
  }

  Future<bool> _consentDialog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('متابعة التواجد في مكان المذاكرة'),
        content: const SingleChildScrollView(
          child: Text(
            'عند التفعيل يتحقق التطبيق من تواجدك داخل مكان المذاكرة الذي حددته، وفقط خلال الأوقات التي وضعتها في جدولك.\n\n'
            '• يستخدم موقع هاتفك أثناء الجدول حتى لو قفلت الشاشة أو خرجت من التطبيق، وتظهر لك دائماً علامة تدل على ذلك (إشعار في أندرويد، ومؤشر الموقع في iOS).\n'
            '• لا تُحفظ مسارات ولا إحداثيات. يُرسل فقط: هل أنت في المكان أم لا، وتقريب للمسافة.\n'
            '• تتوقف المتابعة تلقائياً بانتهاء وقت الجدول.\n'
            '• تستطيع إيقافها في أي وقت، وعندها تُحذف كل بياناتها.\n'
            '• قد تتوقف إذا أغلقت التطبيق بالقوة (خصوصاً في iPhone) أو إذا أوقفه الهاتف لتوفير البطارية.\n'
            '• إن كان عمرك أقل من 18 سنة فلازم موافقة ولي أمرك.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لا أوافق')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('أوافق (أو وافق ولي أمري)')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _toggle(bool on) async {
    if (on) {
      if (_lat == null || _windows.isEmpty) {
        setState(() => _msg = 'أضف وقت مذاكرة واحداً على الأقل وحدد المكان أولاً.');
        return;
      }
      if (!await _save()) return;
      if (!_consent) {
        if (!await _consentDialog()) return;
        if (!await Api.presenceConsent()) { setState(() => _msg = 'تعذر حفظ الموافقة.'); return; }
        _consent = true;
      }
      final r = await PresenceService.start();
      setState(() {
        if (r == null) {
          _msg = 'المتابعة تعمل الآن خلال وقت الجدول.';
        } else if (r == PresenceService.outsideWindow) {
          _msg = 'تم التفعيل. ستبدأ المتابعة عندما تفتح التطبيق في وقت من جدولك.';
        } else {
          _msg = r;
        }
      });
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('إيقاف المتابعة؟'),
          content: const Text('ستتوقف المتابعة وتُحذف كل بيانات التواجد المسجلة عنك.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إيقاف وحذف')),
          ],
        ),
      );
      if (ok != true) return;
      await PresenceService.stop();
      await Api.presenceRevoke();
      _consent = false;
      setState(() => _msg = 'تم إيقاف المتابعة وحذف بياناتها.');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return Scaffold(appBar: AppBar(title: const Text('جدول المذاكرة')), body: const Center(child: CircularProgressIndicator()));
    final tracking = _consent;
    return Scaffold(
      appBar: AppBar(title: const Text('جدول المذاكرة')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('أوقات المذاكرة', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (var i = 0; i < _windows.length; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                DropdownButton<int>(
                  value: (_windows[i]['day'] as num).toInt(),
                  items: [for (final e in _days.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: (v) => setState(() => _windows[i]['day'] = v),
                ),
                const Spacer(),
                TextButton(onPressed: () => _pickTime(i, 'start'), child: Text('من ${_windows[i]['start']}')),
                TextButton(onPressed: () => _pickTime(i, 'end'), child: Text('إلى ${_windows[i]['end']}')),
                IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _windows.removeAt(i))),
              ]),
            ),
          ),
        if (_windows.length < 21)
          TextButton.icon(
            onPressed: () => setState(() => _windows.add({'day': DateTime.now().weekday, 'start': '16:00', 'end': '18:00'})),
            icon: const Icon(Icons.add),
            label: const Text('إضافة وقت'),
          ),
        const Divider(height: 32),
        Text('مكان المذاكرة', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        TextField(controller: _label, decoration: const InputDecoration(labelText: 'اسم المكان (مثل: البيت، المكتبة)', border: OutlineInputBorder())),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _useMyLocation, icon: const Icon(Icons.my_location), label: Text(_lat == null ? 'استخدم موقعي الحالي كمكان للمذاكرة' : 'تم تحديد المكان (اضغط لتحديثه)')),
        const SizedBox(height: 8),
        Text('نطاق المكان: ${_radius.round()} متر'),
        Slider(value: _radius, min: 50, max: 500, divisions: 9, onChanged: (v) => setState(() => _radius = v)),
        const SizedBox(height: 8),
        SizedBox(width: double.infinity, child: FilledButton(onPressed: _saving ? null : _save, child: const Text('حفظ الجدول'))),
        const Divider(height: 32),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: tracking,
          onChanged: _toggle,
          title: const Text('متابعة التواجد خلال الجدول'),
          subtitle: const Text('اختيارية، وتستطيع إيقافها وحذف بياناتها في أي وقت'),
        ),
        if (_msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_msg!)),
      ]),
    );
  }
}
