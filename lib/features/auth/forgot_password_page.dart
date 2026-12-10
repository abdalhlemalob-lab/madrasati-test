import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../data/repositories/student_repository.dart';

/// استعادة كلمة المرور برمز من 6 أرقام يصل إلى البريد.
/// الخطوة 1: إدخال البريد. الخطوة 2: الرمز وكلمة المرور الجديدة.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _emailKey = GlobalKey<FormState>();
  final _resetKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _repo = StudentRepository();

  bool _codeSent = false;
  bool _busy = false;
  String? _notice;
  bool _noticeIsError = true;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (!_emailKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _repo.sendRecoveryCode(_email.text.trim());
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _noticeIsError = false;
        _notice = 'أرسلنا رمزاً من 6 أرقام إلى بريدك. راجع صندوق الوارد أو الرسائل غير الهامة.';
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _noticeIsError = true;
          _notice = _withDetail(e);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (!_resetKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      await _repo.resetPasswordWithCode(
        _email.text.trim(),
        _code.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تغيير كلمة المرور')),
      );
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _noticeIsError = true;
          _notice = _withDetail(e);
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // تفصيل تقني مؤقت لتشخيص المشكلة، نحذفه بعد نجاح التجربة.
  String _withDetail(Object e) {
    final base = arabicError(e);
    if (e is AuthException) {
      return '$base\n(${e.statusCode ?? '-'}: ${e.message})';
    }
    return '$base\n($e)';
  }

  Widget _spinner() => const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('استعادة كلمة المرور')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _codeSent
                    ? 'أدخل الرمز الذي وصلك وكلمة المرور الجديدة'
                    : 'أدخل بريدك الإلكتروني وسنرسل لك رمزاً لإعادة تعيين كلمة المرور',
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 24),
              Form(
                key: _emailKey,
                child: TextFormField(
                  controller: _email,
                  enabled: !_codeSent && !_busy,
                  keyboardType: TextInputType.emailAddress,
                  decoration:
                      const InputDecoration(labelText: 'البريد الإلكتروني'),
                  validator: (v) =>
                      (v == null || !v.contains('@') || !v.contains('.'))
                          ? 'أدخل بريداً إلكترونياً صحيحاً'
                          : null,
                ),
              ),
              if (_codeSent) ...[
                const SizedBox(height: 16),
                Form(
                  key: _resetKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _code,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        decoration:
                            const InputDecoration(labelText: 'الرمز (6 أرقام)'),
                        validator: (v) =>
                            (v ?? '').trim().length != 6
                                ? 'الرمز مكوّن من 6 أرقام'
                                : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        decoration: const InputDecoration(
                            labelText: 'كلمة المرور الجديدة'),
                        validator: (v) => (v ?? '').length < 8
                            ? 'كلمة المرور 8 أحرف على الأقل'
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
              if (_notice != null) ...[
                const SizedBox(height: 16),
                Text(
                  _notice!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color:
                        _noticeIsError ? AppColors.error : AppColors.black,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : (_codeSent ? _reset : _sendCode),
                child: _busy
                    ? _spinner()
                    : Text(_codeSent ? 'تغيير كلمة المرور' : 'إرسال الرمز'),
              ),
              if (_codeSent)
                TextButton(
                  onPressed: _busy ? null : _sendCode,
                  child: const Text('إعادة إرسال الرمز'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
