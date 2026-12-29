import 'package:flutter/material.dart';
import '../services/api.dart';

class RedeemScreen extends StatefulWidget {
  const RedeemScreen({super.key});
  @override
  State<RedeemScreen> createState() => _RedeemScreenState();
}

class _RedeemScreenState extends State<RedeemScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _msg;
  bool _ok = false;

  static const _errors = {
    'invalid_code': 'الكود غير صحيح.',
    'expired': 'انتهت صلاحية الكود.',
    'used_up': 'هذا الكود استُخدم بالكامل.',
    'already_redeemed': 'استخدمت هذا الكود من قبل.',
  };

  Future<void> _redeem() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    setState(() { _busy = true; _msg = null; });
    final r = await Api.redeem(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _ok = r['ok'] == true;
      if (_ok) {
        final until = DateTime.tryParse('${r['access_until']}')?.toLocal();
        _msg = (until != null && until.year >= 2090)
            ? 'تم التفعيل مدى الحياة 🎉'
            : 'تم التفعيل حتى ${until?.toString().split(' ').first} 🎉';
      } else {
        _msg = _errors[r['error']] ?? 'حدث خطأ، حاول مرة أخرى.';
      }
    });
  }

  @override
  void dispose() { _code.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('كود الهدية')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Icon(Icons.card_giftcard_rounded, size: 72),
          const SizedBox(height: 24),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            decoration: const InputDecoration(labelText: 'اكتب الكود', hintText: 'XXXX-XXXX-XXXX', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity, height: 48,
            child: FilledButton(onPressed: _busy ? null : _redeem,
              child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('تفعيل')),
          ),
          if (_msg != null)
            Padding(padding: const EdgeInsets.only(top: 16),
              child: Text(_msg!, textAlign: TextAlign.center,
                style: TextStyle(color: _ok ? Colors.green : Theme.of(context).colorScheme.error))),
        ]),
      ),
    );
  }
}
