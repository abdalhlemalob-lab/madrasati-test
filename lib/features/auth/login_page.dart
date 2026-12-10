import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../data/repositories/student_repository.dart';
import 'forgot_password_page.dart';

/// تسجيل الدخول وإنشاء الحساب بالبريد وكلمة المرور.
/// تسجيل Google وFacebook يُضاف لاحقاً بعد ضبط المزودين.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repo = StudentRepository();

  bool _isRegister = false;
  bool _busy = false;
  String? _notice;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final email = _email.text.trim();
      final password = _password.text;

      if (_isRegister) {
        final active = await _repo.signUp(email, password);
        if (!active) {
          if (!mounted) return;
          setState(() {
            _isRegister = false;
            _notice = 'أرسلنا رابط التحقق إلى بريدك. بعد التحقق سجّل الدخول.';
          });
          return;
        }
      } else {
        await _repo.signIn(email, password);
      }

      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } catch (e) {
      if (mounted) setState(() => _notice = arabicError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minPassword = _isRegister ? 8 : 6;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.school_rounded,
                    size: 96, color: AppColors.black),
                const SizedBox(height: 16),
                Text(
                  _isRegister ? 'إنشاء حساب جديد' : 'تسجيل الدخول',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 32),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration:
                      const InputDecoration(labelText: 'البريد الإلكتروني'),
                  validator: (v) => (v == null ||
                          !v.contains('@') ||
                          !v.contains('.'))
                      ? 'أدخل بريداً إلكترونياً صحيحاً'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _password,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'كلمة المرور'),
                  validator: (v) => (v ?? '').length < minPassword
                      ? 'كلمة المرور $minPassword أحرف على الأقل'
                      : null,
                ),
                if (_notice != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    _notice!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_isRegister ? 'إنشاء الحساب' : 'دخول'),
                ),
                if (!_isRegister)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ForgotPasswordPage(
                                  initialEmail: _email.text.trim()),
                            )),
                    child: const Text('نسيت كلمة المرور؟'),
                  ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _isRegister = !_isRegister;
                            _notice = null;
                          }),
                  child: Text(_isRegister
                      ? 'لدي حساب بالفعل'
                      : 'ليس لديّ حساب، إنشاء حساب'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
