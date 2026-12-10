import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../data/repositories/student_repository.dart';

/// حذف الحساب: تحذير وتأكيد بكتابة كلمة، ثم تعطيل الحساب وتسجيل الخروج.
class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  static const _word = 'احذف';
  final _repo = StudentRepository();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await _repo.requestAccountDeletion();
      await _repo.signOut();
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(arabicError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = _confirm.text.trim() == _word;
    return Scaffold(
      appBar: AppBar(title: const Text('حذف الحساب')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 36),
                  const SizedBox(height: 10),
                  Text('هل تريد حذف حسابك؟',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                    'سيُعطَّل حسابك فوراً، وتُحذف بياناتك نهائياً: الحساب والملف '
                    'الشخصي واختياراتك وإجاباتك ودرجاتك وترتيبك، خلال مدة أقصاها 30 يوماً. '
                    'لا يمكن التراجع عن هذا الإجراء بعد تأكيده.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(height: 1.8, color: AppColors.charcoal),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'للحفاظ على حسابك يمكنك العودة بدلاً من المتابعة.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirm,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'للتأكيد اكتب كلمة «$_word»',
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: (!ready || _busy) ? null : _delete,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('تأكيد حذف الحساب'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: const Text('العودة'),
            ),
          ],
        ),
      ),
    );
  }
}
