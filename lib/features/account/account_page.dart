import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../data/repositories/admin_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../admin/admin_home_page.dart';

/// تبويب الحساب: بيانات الطالب وتسجيل الخروج.
/// التعديل والإعدادات وحذف الحساب تُضاف في خطوات لاحقة.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key});

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _repo = StudentRepository();
  late Future<Map<String, dynamic>?> _profile;
  late Future<bool> _isAdmin;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _profile = _repo.fetchProfile();
    _isAdmin = AdminRepository().isAdmin().catchError((_) => false);
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await _repo.signOut();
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        Text(
          'الحساب',
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        FutureBuilder<Map<String, dynamic>?>(
          future: _profile,
          builder: (context, snap) {
            final p = snap.data;
            return SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Line(label: 'الاسم', value: p?['real_name'] as String?),
                  const SizedBox(height: 12),
                  _Line(
                    label: 'الاسم المستعار',
                    value: p?['alias_name'] as String?,
                  ),
                  const SizedBox(height: 12),
                  _Line(label: 'البريد', value: _repo.email),
                ],
              ),
            );
          },
        ),
        FutureBuilder<bool>(
          future: _isAdmin,
          builder: (context, snap) {
            if (snap.data != true) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 16),
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AdminHomePage(),
                  ),
                ),
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('لوحة الإدارة'),
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _busy ? null : _signOut,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('تسجيل الخروج'),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey)),
        const SizedBox(height: 2),
        Text(
          (value == null || value!.isEmpty) ? '—' : value!,
          style: theme.textTheme.bodyLarge,
        ),
      ],
    );
  }
}
