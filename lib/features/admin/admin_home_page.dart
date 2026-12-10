import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import '../../app/routes.dart';
import '../../data/repositories/student_repository.dart';
import '../onboarding/track_choice_page.dart';
import 'admin_books_page.dart';
import 'admin_sessions_page.dart';
import 'admin_students_page.dart';

/// رئيسية الإدارة: أرقام سريعة وأقسام العمل.
class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key, this.standalone = false});

  /// true عند دخول المشرف مباشرة (بلا مسار): يظهر خروج وزر تجربة الطالب.
  final bool standalone;

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  final _repo = AdminRepository();
  late Future<Map<String, int>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.overview();
  }

  void _reload() => setState(() => _future = _repo.overview());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('الإدارة'),
        automaticallyImplyLeading: !widget.standalone,
        actions: [
          if (widget.standalone)
            IconButton(
              tooltip: 'تسجيل الخروج',
              icon: const Icon(Icons.logout_rounded),
              onPressed: () async {
                final nav = Navigator.of(context);
                await StudentRepository().signOut();
                nav.pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
              },
            ),
        ],
      ),
      body: SafeArea(
        child: FutureBuilder<Map<String, int>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.lock_outline_rounded,
                title: 'تعذر تحميل لوحة الإدارة',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final o = snap.data!;
            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  Row(
                    children: [
                      Expanded(child: _Stat('الطلاب', o['students'] ?? 0)),
                      const SizedBox(width: 10),
                      Expanded(child: _Stat('الدورات', o['sessions'] ?? 0)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _Stat('الكتب', o['books'] ?? 0)),
                      const SizedBox(width: 10),
                      Expanded(
                          child:
                              _Stat('أسئلة المراجعة', o['review_questions'] ?? 0)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'الأقسام',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  _Entry(
                    icon: Icons.event_note_outlined,
                    title: 'الدورات والامتحانات',
                    subtitle: 'المواعيد وأسئلة الامتحانات واستيرادها',
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const AdminSessionsPage(),
                      ));
                      _reload();
                    },
                  ),
                  const SizedBox(height: 10),
                  _Entry(
                    icon: Icons.menu_book_outlined,
                    title: 'الكتب والوحدات وأسئلة المراجعة',
                    subtitle: 'رفع الكتب، الوحدات، الدروس، الأسئلة واستيرادها',
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const AdminBooksPage(),
                      ));
                      _reload();
                    },
                  ),
                  if (widget.standalone) ...[
                    const SizedBox(height: 10),
                    _Entry(
                      icon: Icons.school_outlined,
                      title: 'تجربة التطبيق كطالب',
                      subtitle: 'اختر مساراً لترى تجربة الطالب',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TrackChoicePage(),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _Entry(
                    icon: Icons.groups_outlined,
                    title: 'الطلاب والمتابعة',
                    subtitle: 'بحث، نتائج، إيقاف الحسابات، وطلبات الحذف',
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => const AdminStudentsPage(),
                      ));
                      _reload();
                    },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
          ),
        ],
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: SoftCard(
          child: Row(
            children: [
              Icon(icon, size: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.grey),
                    ),
                  ],
                ),
              ),
              if (enabled)
                const Icon(Icons.chevron_left, color: AppColors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
