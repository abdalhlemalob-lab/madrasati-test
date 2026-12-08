import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../data/repositories/student_repository.dart';

/// إكمال الملف: الاسم الحقيقي (يُحفظ مرة واحدة) والاسم المستعار للوحة الترتيب.
class CompleteProfilePage extends StatefulWidget {
  const CompleteProfilePage({super.key});

  @override
  State<CompleteProfilePage> createState() => _CompleteProfilePageState();
}

class _CompleteProfilePageState extends State<CompleteProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _realName = TextEditingController();
  final _alias = TextEditingController();
  final _repo = StudentRepository();
  bool _busy = false;

  @override
  void dispose() {
    _realName.dispose();
    _alias.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await _repo.completeProfile(_realName.text.trim(), _alias.text.trim());
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(arabicError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('أكمل ملفك')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'الاسم الحقيقي يُحفظ مرة واحدة ولا يُغيَّر إلا من الإدارة.\n'
                  'الاسم المستعار يظهر في لوحة الترتيب ويمكن تغييره كل 30 يوماً.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: AppColors.grey, height: 1.7),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _realName,
                  decoration: const InputDecoration(labelText: 'الاسم الحقيقي'),
                  validator: (v) {
                    final len = (v ?? '').trim().length;
                    return (len < 2 || len > 100)
                        ? 'الاسم بين حرفين و100 حرف'
                        : null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _alias,
                  decoration: const InputDecoration(
                      labelText: 'الاسم المستعار (للترتيب)'),
                  validator: (v) {
                    final len = (v ?? '').trim().length;
                    return (len < 2 || len > 30)
                        ? 'الاسم المستعار بين 2 و30 حرفاً'
                        : null;
                  },
                ),
                const SizedBox(height: 32),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: const Text('حفظ والمتابعة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
