import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api.dart';
import '../services/shop_logic.dart';

/// شحن الحساب عبر «ادفع في فوري»: يحصل الطالب على رقم دفع ويسدده من أي فرع/تطبيق/ماكينة فوري.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});
  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  final _mobile = TextEditingController();
  List<Map<String, dynamic>> _plans = [];
  bool _loading = true, _fawryOn = true, _paymobOn = true, _busy = false, _paid = false;
  String _method = 'fawry'; // fawry | paymob
  String? _msg, _paymentId, _ref, _checkoutUrl, _amount, _paidUntil;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await Api.getPlans();
      setState(() {
        _plans = (r['plans'] as List).cast<Map<String, dynamic>>();
        _fawryOn = r['fawry_enabled'] == true;
        _paymobOn = r['paymob_enabled'] == true;
        _method = _fawryOn ? 'fawry' : (_paymobOn ? 'paymob' : 'fawry');
        _loading = false;
      });
    } catch (_) {
      setState(() { _loading = false; _msg = 'تعذر تحميل الباقات. تأكد من الاتصال.'; });
    }
  }

  static const _errors = {
    'bad_mobile': 'اكتب رقم موبايل مصري صحيح (11 رقم).',
    'bad_plan': 'الباقة غير متاحة.',
    'payments_unavailable': 'الشحن غير متاح حالياً.',
    'fawry_error': 'تعذر إنشاء طلب الدفع من فوري. حاول بعد قليل.',
    'paymob_error': 'تعذر إنشاء طلب الدفع. حاول بعد قليل.',
  };

  Future<void> _buy(Map<String, dynamic> plan) async {
    final mobile = normalizeDigits(_mobile.text).trim();
    if (!isValidEgMobile(mobile)) {
      setState(() => _msg = _errors['bad_mobile']);
      return;
    }
    setState(() { _busy = true; _msg = null; });
    final r = await Api.createPayment(plan['id'] as String, mobile, provider: _method);
    if (!mounted) return;
    if (r['payment_id'] == null) {
      setState(() { _busy = false; _msg = _errors[r['error']] ?? 'حدث خطأ، حاول مرة أخرى.'; });
      return;
    }
    setState(() {
      _busy = false;
      _paymentId = r['payment_id'] as String;
      _ref = r['reference_number'] == null ? null : '${r['reference_number']}';
      _checkoutUrl = r['checkout_url'] as String?;
      _amount = fmtPrice(r['amount']);
    });
    if (_checkoutUrl != null) {
      final uri = Uri.tryParse(_checkoutUrl!);
      if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 10), (_) => _check(silent: true));
  }

  Future<void> _check({bool silent = false}) async {
    final id = _paymentId;
    if (id == null || _paid) return;
    if (!silent) setState(() { _busy = true; _msg = null; });
    final r = await Api.checkPayment(id);
    if (!mounted) return;
    if (r['status'] == 'paid') {
      _poll?.cancel();
      final until = DateTime.tryParse('${r['access_until']}')?.toLocal();
      setState(() { _busy = false; _paid = true; _paidUntil = until?.toString().split(' ').first; });
    } else if (r['status'] == 'expired') {
      _poll?.cancel();
      setState(() { _busy = false; _paymentId = null; _ref = null; _msg = 'انتهت صلاحية رقم الدفع. اطلب رقماً جديداً.'; });
    } else if (!silent) {
      setState(() { _busy = false; _msg = 'لسه الدفع ما وصلش. بعد ما تدفع انتظر دقيقة وجرّب تاني.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('شحن الحساب')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(20), children: [
              if (_paid) ...[
                const Icon(Icons.check_circle_rounded, size: 72, color: Colors.green),
                const SizedBox(height: 12),
                Text('تم الشحن بنجاح 🎉${_paidUntil != null ? '\nحسابك مفعّل حتى $_paidUntil' : ''}',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, height: 1.6)),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
              ] else if (_ref != null) ...[
                const Text('رقم الدفع من فوري', style: TextStyle(fontSize: 16)),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(children: [
                      SelectableText(_ref!, textDirection: TextDirection.ltr,
                          style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold, letterSpacing: 2, color: cs.primary)),
                      const SizedBox(height: 6),
                      Text('المبلغ: $_amount ج.م', style: const TextStyle(fontSize: 16)),
                      TextButton.icon(
                        onPressed: () => Clipboard.setData(ClipboardData(text: _ref!)),
                        icon: const Icon(Icons.copy, size: 18),
                        label: const Text('نسخ الرقم'),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'ازاي تدفع؟\n'
                  '• من أي فرع أو ماكينة فوري: قول «ادفع بالرقم المرجعي» واكتب الرقم.\n'
                  '• أو من تطبيق فوري / المحافظ الإلكترونية اللي بتدعم الدفع برقم فوري.\n'
                  '• بعد الدفع الحساب بيتفعّل تلقائياً (ممكن ياخد دقيقة).',
                  style: TextStyle(height: 1.7),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : () => _check(),
                  child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('دفعت — تحقق من الدفع'),
                ),
                TextButton(
                  onPressed: _busy ? null : () { _poll?.cancel(); setState(() { _paymentId = null; _ref = null; _msg = null; }); },
                  child: const Text('رجوع للباقات'),
                ),
              ] else if (_checkoutUrl != null) ...[
                const Icon(Icons.open_in_new_rounded, size: 56),
                const SizedBox(height: 10),
                const Text('اتفتحت صفحة الدفع في المتصفح', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.6)),
                const SizedBox(height: 6),
                Text('اختر فيزا أو فودافون كاش أو اتصالات كاش أو وي كاش أو أورانج كاش، وادفع $_amount ج.م.',
                    textAlign: TextAlign.center, style: const TextStyle(height: 1.7)),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () async { final u = Uri.tryParse(_checkoutUrl!); if (u != null) await launchUrl(u, mode: LaunchMode.externalApplication); },
                  icon: const Icon(Icons.open_in_browser_rounded), label: const Text('إعادة فتح صفحة الدفع'),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _busy ? null : () => _check(),
                  child: _busy ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('دفعت — تحقق من الدفع'),
                ),
                TextButton(
                  onPressed: _busy ? null : () { _poll?.cancel(); setState(() { _paymentId = null; _checkoutUrl = null; _msg = null; }); },
                  child: const Text('رجوع للباقات'),
                ),
              ] else if (!_fawryOn && !_paymobOn) ...[
                const Text('الشحن غير متاح حالياً. لو عندك كود هدية فعّل حسابك من الشاشة الرئيسية.', style: TextStyle(height: 1.6)),
              ] else ...[
                const Text('اختار الباقة وهنديك رقم تدفع بيه في أي مكان فيه فوري.', style: TextStyle(fontSize: 15, height: 1.6)),
                const SizedBox(height: 14),
                TextField(
                  controller: _mobile,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  maxLength: 11,
                  decoration: const InputDecoration(labelText: 'رقم موبايلك (مطلوب من فوري)', border: OutlineInputBorder(), counterText: ''),
                ),
                const SizedBox(height: 14),
                if (_fawryOn && _paymobOn)
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'fawry', label: Text('فوري'), icon: Icon(Icons.store_rounded)),
                      ButtonSegment(value: 'paymob', label: Text('فيزا / محافظ'), icon: Icon(Icons.credit_card_rounded)),
                    ],
                    selected: {_method},
                    onSelectionChanged: (s) => setState(() => _method = s.first),
                  ),
                const SizedBox(height: 12),
                for (final p in _plans)
                  Card(
                    child: ListTile(
                      title: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${p['days']} يوم'),
                      trailing: FilledButton(
                        onPressed: _busy ? null : () => _buy(p),
                        child: Text('${fmtPrice(p['price_egp'])} ج.م'),
                      ),
                    ),
                  ),
              ],
              if (_msg != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_msg!, style: TextStyle(color: cs.error, height: 1.5)),
                ),
            ]),
    );
  }
}
