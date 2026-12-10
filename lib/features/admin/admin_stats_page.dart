import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_widgets.dart';

/// مؤشرات دورة: لكل مادة المؤهلون والمبتدئون والمسلّمون والمتوسط.
class AdminStatsPage extends StatefulWidget {
  const AdminStatsPage({super.key, required this.session});

  final AdminSession session;

  @override
  State<AdminStatsPage> createState() => _AdminStatsPageState();
}

class _AdminStatsPageState extends State<AdminStatsPage> {
  final _repo = AdminRepository();
  late Future<List<AdminSessionStat>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.sessionStats(widget.session.id);
  }

  void _reload() =>
      setState(() => _future = _repo.sessionStats(widget.session.id));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text('مؤشرات ${widget.session.title}')),
      body: SafeArea(
        child: FutureBuilder<List<AdminSessionStat>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل المؤشرات',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final list = snap.data!;
            if (list.isEmpty) {
              return const StateView(
                icon: Icons.bar_chart_rounded,
                title: 'لا توجد مواد في هذه الدورة',
              );
            }
            return RefreshIndicator(
              onRefresh: () async => _reload(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  for (final s in list) ...[
                    SoftCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${s.subjectName} - ${s.trackName}',
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text('اليوم ${s.examDay}',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.grey)),
                          const SizedBox(height: 8),
                          Wrap(spacing: 6, runSpacing: 4, children: [
                            AdminTag('المؤهلون ${s.eligible}'),
                            AdminTag('بدأوا ${s.started}'),
                            AdminTag('نتائجهم ${s.finished}'),
                            AdminTag(
                              s.average == null
                                  ? 'المتوسط -'
                                  : 'المتوسط ${s.average!.toStringAsFixed(1)}',
                              strong: s.average != null,
                            ),
                            AdminTag('أصفار ${s.zeros}'),
                          ]),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
