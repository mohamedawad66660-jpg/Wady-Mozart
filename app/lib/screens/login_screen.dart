import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _name = TextEditingController();
  bool _signup = false, _busy = false;
  String? _msg;

  Future<void> _submit() async {
    setState(() { _busy = true; _msg = null; });
    final auth = Supabase.instance.client.auth;
    try {
      if (_signup) {
        await auth.signUp(
          email: _email.text.trim(),
          password: _pass.text,
          data: {'full_name': _name.text.trim()},
        );
        setState(() => _msg = 'تم إنشاء الحساب. افتح بريدك وأكد الإيميل ثم سجّل الدخول.');
        _signup = false;
      } else {
        await auth.signInWithPassword(
            email: _email.text.trim(), password: _pass.text);
      }
    } on AuthException catch (e) {
      setState(() => _msg = e.message);
    } catch (_) {
      setState(() => _msg = 'حدث خطأ، حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.school_rounded, size: 72, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 12),
                Text('مذاكرتي', style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 32),
                if (_signup) ...[
                  TextField(controller: _name, decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder())),
                  const SizedBox(height: 12),
                ],
                TextField(controller: _email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'البريد الإلكتروني', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور', border: OutlineInputBorder())),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_signup ? 'إنشاء حساب' : 'تسجيل الدخول'),
                  ),
                ),
                if (_msg != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_msg!, textAlign: TextAlign.center)),
                TextButton(
                  onPressed: () => setState(() => _signup = !_signup),
                  child: Text(_signup ? 'عندي حساب بالفعل' : 'إنشاء حساب جديد'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
