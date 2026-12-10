import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/user_avatar.dart';
import '../../data/repositories/admin_repository.dart';
import '../../data/repositories/student_repository.dart';
import '../admin/admin_home_page.dart';
import 'edit_profile_page.dart';
import 'settings_page.dart';
import '../legal/delete_account_page.dart';
import '../legal/help_page.dart';
import '../legal/legal_content.dart';
import '../legal/legal_page.dart';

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

  void _open(Widget page) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
  }

  /// يفتح صفحة قد تغيّر بيانات الطالب، ثم يحدّث البطاقة عند العودة.
  Future<void> _openAndRefresh(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) setState(() => _profile = _repo.fetchProfile());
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
                  Center(
                    child: UserAvatar(
                      name: (p?['alias_name'] as String?) ?? '',
                      url: _repo.avatarUrlFor(p?['avatar_path'] as String?),
                      size: 84,
                    ),
                  ),
                  const SizedBox(height: 16),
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
        const SizedBox(height: 16),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _MenuTile(
                icon: Icons.edit_outlined,
                label: 'تعديل الملف الشخصي',
                onTap: () => _openAndRefresh(const EditProfilePage()),
              ),
              _MenuTile(
                icon: Icons.settings_outlined,
                label: 'الإعدادات',
                onTap: () => _open(const SettingsPage()),
              ),
            ],
          ),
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
        const SizedBox(height: 20),
        SoftCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _MenuTile(
                icon: Icons.help_outline_rounded,
                label: 'مساعدة وتواصل',
                onTap: () => _open(const HelpPage()),
              ),
              _MenuTile(
                icon: Icons.privacy_tip_outlined,
                label: 'سياسة الخصوصية',
                onTap: () => _open(const LegalPage(
                  title: 'سياسة الخصوصية',
                  sections: privacySections,
                )),
              ),
              _MenuTile(
                icon: Icons.description_outlined,
                label: 'الشروط والأحكام',
                onTap: () => _open(const LegalPage(
                  title: 'الشروط والأحكام',
                  sections: termsSections,
                )),
              ),
              _MenuTile(
                icon: Icons.delete_outline_rounded,
                label: 'حذف الحساب',
                onTap: () => _open(const DeleteAccountPage()),
              ),
            ],
          ),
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

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_left, color: AppColors.grey),
      onTap: onTap,
    );
  }
}
