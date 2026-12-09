import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/disclaimer_banner.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';
import 'exam_details_page.dart';
import 'exam_labels.dart';

/// تبويب الامتحانات: امتحانات الطالب السبعة وحالة كل منها.
class ExamsPage extends StatefulWidget {
  const ExamsPage({super.key});

  @override
  State<ExamsPage> createState() => _ExamsPageState();
}

class _ExamsPageState extends State<ExamsPage> {
  final _repo = StudentRepository();
  late Future<ExamsData> _future;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _future = _repo.fetchExams();
    // تحديث النصوص (بعد كذا دقيقة...) كل نصف دقيقة دون إعادة تحميل.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _reload() => setState(() => _future = _repo.fetchExams());

  Future<void> _refresh() async {
    final next = _repo.fetchExams();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {
      // يظهر الخطأ عبر FutureBuilder.
    }
  }

  Future<void> _open(ExamItem exam, ExamsData data) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamDetailsPage(exam: exam, serverOffset: data.serverOffset),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<ExamsData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return StateView(
            icon: Icons.wifi_off_rounded,
            title: 'تعذر تحميل الامتحانات',
            message: arabicError(snap.error!),
            actionLabel: 'إعادة المحاولة',
            onAction: _reload,
          );
        }
        final data = snap.data!;
        final theme = Theme.of(context);

        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              const DisclaimerBanner(),
              const SizedBox(height: 16),
              Text(
                'الامتحانات',
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'لكل مادة يوم محدد، ومدة الجلسة ساعتان تقريباً.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: AppColors.grey),
              ),
              const SizedBox(height: 16),
              if (data.exams.isEmpty)
                const SizedBox(
                  height: 320,
                  child: StateView(
                    icon: Icons.event_available_outlined,
                    title: 'لم يُعتمد جدول الامتحانات بعد',
                    message: 'ستظهر هنا امتحاناتك ومواعيدها عند اعتمادها.',
                  ),
                )
              else
                for (final e in data.exams) ...[
                  _ExamTile(
                    exam: e,
                    serverNow: data.serverNow,
                    onTap: () => _open(e, data),
                  ),
                  const SizedBox(height: 10),
                ],
            ],
          ),
        );
      },
    );
  }
}

class _ExamTile extends StatelessWidget {
  const _ExamTile({
    required this.exam,
    required this.serverNow,
    required this.onTap,
  });

  final ExamItem exam;
  final DateTime serverNow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = exam.phase(serverNow);
    final highlight = phase == ExamPhase.open || phase == ExamPhase.inProgress;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: SoftCard(
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: highlight ? AppColors.black : AppColors.greyLight,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                '${exam.examDay}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: highlight ? AppColors.white : AppColors.charcoal,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exam.isElective
                        ? '${exam.subjectName} (اختيارية)'
                        : exam.subjectName,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    examStatusLabel(exam, serverNow),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: highlight ? AppColors.black : AppColors.grey,
                      fontWeight:
                          highlight ? FontWeight.w700 : FontWeight.w400,
                    ),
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
