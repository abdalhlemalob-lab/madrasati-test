import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';

/// المراجعة العامة: وحدات المادة. أسئلة الوحدة تُضاف في الخطوة التالية.
class ReviewUnitsPage extends StatefulWidget {
  const ReviewUnitsPage({super.key, required this.subject});

  final HomeSubject subject;

  @override
  State<ReviewUnitsPage> createState() => _ReviewUnitsPageState();
}

class _ReviewUnitsPageState extends State<ReviewUnitsPage> {
  final _repo = StudentRepository();
  late Future<List<UnitItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.fetchUnits(widget.subject.subjectId);
  }

  void _reload() => setState(
        () => _future = _repo.fetchUnits(widget.subject.subjectId),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('المراجعة العامة')),
      body: SafeArea(
        child: FutureBuilder<List<UnitItem>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل الوحدات',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final units = snap.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Text(
                  widget.subject.nameAr,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'مراجعة شاملة حسب الوحدات. ابدأ من أي وحدة متاحة، '
                  'ويمكنك إعادة مراجعة الوحدات السابقة في أي وقت.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.grey, height: 1.7),
                ),
                const SizedBox(height: 20),
                Text(
                  'وحدات المادة',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                if (units.isEmpty)
                  SoftCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.library_books_outlined,
                            size: 40, color: AppColors.grey),
                        const SizedBox(height: 10),
                        Text(
                          'ستظهر وحدات المادة هنا',
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'سيتم عرض وحدات الكتاب وأسئلة المراجعة عند ربط '
                          'المادة بالمحتوى التعليمي.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.grey, height: 1.7),
                        ),
                      ],
                    ),
                  )
                else
                  for (final u in units) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content:
                              Text('أسئلة المراجعة تُضاف في الخطوة التالية.'),
                        ),
                      ),
                      child: SoftCard(
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.greyLight,
                              child: Text(
                                '${u.order}',
                                style: const TextStyle(
                                    color: AppColors.charcoal,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.title,
                                    style: theme.textTheme.titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    u.bookTitle,
                                    style: theme.textTheme.bodySmall
                                        ?.copyWith(color: AppColors.grey),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_left,
                                color: AppColors.grey),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 14),
                Text(
                  'طريقة المراجعة',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                const _Rule(
                  icon: Icons.info_outline_rounded,
                  text: 'تُراجع أسئلة المادة حسب الوحدات، وليست امتحاناً رسمياً.',
                ),
                const _Rule(
                  icon: Icons.replay_rounded,
                  text: 'يمكن إعادة أي وحدة سابقة متى أردت.',
                ),
                const _Rule(
                  icon: Icons.shield_outlined,
                  text: 'تقدم المراجعة لا يدخل في النتيجة الرسمية أو الترتيب.',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.grey),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppColors.grey, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}
