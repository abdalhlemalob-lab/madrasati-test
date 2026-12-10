import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/disclaimer_banner.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../core/widgets/user_avatar.dart';
import '../../data/repositories/student_repository.dart';
import '../subject/subject_page.dart';

/// تبويب الرئيسية: بطاقة الطالب، النقاط والترتيب، ثم المواد السبع.
/// تقدّم المراجعة صفر حالياً، ويُربط ببيانات المراجعة عند بنائها.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _repo = StudentRepository();
  late Future<HomeData> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.fetchHomeData();
    profileChanged.addListener(_onProfileChanged);
  }

  @override
  void dispose() {
    profileChanged.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onProfileChanged() {
    if (mounted) _reload();
  }

  void _reload() => setState(() => _future = _repo.fetchHomeData());

  Future<void> _refresh() async {
    final next = _repo.fetchHomeData();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // الخطأ يظهر عبر FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<HomeData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return StateView(
            icon: Icons.wifi_off_rounded,
            title: 'تعذر تحميل بياناتك',
            message: arabicError(snap.error!),
            actionLabel: 'إعادة المحاولة',
            onAction: _reload,
          );
        }
        return _HomeContent(data: snap.data!, onRefresh: _refresh);
      },
    );
  }
}

class _HomeContent extends StatelessWidget {
  const _HomeContent({required this.data, required this.onRefresh});

  final HomeData data;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = data.subjects.length;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          const DisclaimerBanner(),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                UserAvatar(
                  name: data.aliasName ?? data.realName,
                  url: data.avatarUrl,
                  size: 56,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data.realName,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'المساق ${data.trackName} · $total مواد',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.grey),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatCard(
                  label: 'مجموع النقاط',
                  value: '${data.points}',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatCard(
                  label: 'الترتيب الحالي',
                  value: data.rank == null ? '—' : '#${data.rank}',
                  hint: data.rank == null ? 'بعد اكتمال المواد السبع' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'موادك الدراسية',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'تابع مراجعتك للمواد السبع',
            style:
                theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
          ),
          const SizedBox(height: 12),
          for (final s in data.subjects) ...[
            _SubjectTile(
              subject: s,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      SubjectPage(subject: s, trackName: data.trackName),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'تقدم المراجعة العام',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const Text('0%'),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LinearProgressIndicator(
                    value: 0,
                    minHeight: 8,
                    backgroundColor: AppColors.greyLight,
                    color: AppColors.black,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'راجعت 0 من $total مواد',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (hint != null) ...[
            const SizedBox(height: 4),
            Text(
              hint!,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: AppColors.grey),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({required this.subject, required this.onTap});

  final HomeSubject subject;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.greyLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                subject.isElective
                    ? Icons.star_outline_rounded
                    : Icons.menu_book_rounded,
                color: AppColors.charcoal,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject.nameAr,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subject.isElective
                        ? 'اختيارية · لم يبدأ بعد'
                        : 'لم يبدأ بعد',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: AppColors.grey),
          ],
        ),
      ),
    );
  }
}
