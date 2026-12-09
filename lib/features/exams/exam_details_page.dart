import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/format.dart';
import '../../core/widgets/soft_card.dart';
import '../../data/repositories/student_repository.dart';
import 'exam_labels.dart';
import 'exam_result_page.dart';
import 'exam_taking_page.dart';

/// تفاصيل امتحان مادة: الموعد والمدة والتعليمات، وزر البدء حسب الحالة.
class ExamDetailsPage extends StatefulWidget {
  const ExamDetailsPage({
    super.key,
    required this.exam,
    required this.serverOffset,
  });

  final ExamItem exam;
  final Duration serverOffset;

  @override
  State<ExamDetailsPage> createState() => _ExamDetailsPageState();
}

class _ExamDetailsPageState extends State<ExamDetailsPage> {
  final _repo = StudentRepository();
  Timer? _tick;
  bool _busy = false;

  DateTime get _serverNow => DateTime.now().toUtc().add(widget.serverOffset);

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _toast(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(arabicError(e))));
  }

  Future<void> _start() async {
    final exam = widget.exam;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بدء الامتحان'),
        content: Text(
          'ستبدأ جلسة امتحان ${exam.subjectName} الآن، ومدتها '
          '${exam.durationMinutes} دقيقة. يبدأ العدّاد فور الضغط على «ابدأ»، '
          'ولا يتوقف إذا خرجت من التطبيق.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ابدأ'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final attempt = await _repo.startExamAttempt(exam.id);
      if (!mounted) return;
      if (attempt.status != 'in_progress' || attempt.expiresAt == null) {
        // محاولة سابقة منتهية: نعرض نتيجتها.
        await _openResult();
        return;
      }
      await _openTaking(attempt.id, attempt.expiresAt!);
    } catch (e) {
      _toast(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openTaking(String attemptId, DateTime expiresAt) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamTakingPage(
          exam: widget.exam,
          attemptId: attemptId,
          expiresAt: expiresAt,
        ),
      ),
    );
  }

  Future<void> _openResult() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ExamResultPage(exam: widget.exam, expired: false),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final exam = widget.exam;
    final now = _serverNow;
    final phase = exam.phase(now);

    Widget action;
    switch (phase) {
      case ExamPhase.open:
        action = FilledButton(
          onPressed: _busy ? null : _start,
          child: const Text('ابدأ الامتحان'),
        );
      case ExamPhase.inProgress:
        action = FilledButton(
          onPressed: _busy
              ? null
              : () => _openTaking(exam.attemptId!, exam.attemptExpiresAt!),
          child: const Text('متابعة الامتحان'),
        );
      case ExamPhase.awaitingResult:
      case ExamPhase.finished:
        action = FilledButton(
          onPressed: _busy ? null : _openResult,
          child: const Text('عرض النتيجة'),
        );
      case ExamPhase.upcoming:
        action = const FilledButton(onPressed: null, child: Text('لم يحن الموعد بعد'));
      case ExamPhase.missed:
        action = const FilledButton(onPressed: null, child: Text('فات موعد الامتحان'));
    }

    return Scaffold(
      appBar: AppBar(title: Text('امتحان ${exam.subjectName}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    exam.sessionTitle,
                    style: theme.textTheme.labelMedium
                        ?.copyWith(color: AppColors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    exam.subjectName,
                    style: theme.textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  _Row(icon: Icons.event_outlined, text: 'اليوم ${exam.examDay} من الجدول'),
                  _Row(
                    icon: Icons.lock_open_rounded,
                    text: 'يفتح: ${formatDateTimeAr(exam.opensAt)}',
                  ),
                  _Row(
                    icon: Icons.lock_clock_outlined,
                    text: 'يُغلق: ${formatDateTimeAr(exam.closesAt)}',
                  ),
                  _Row(
                    icon: Icons.timer_outlined,
                    text: 'مدة الجلسة: ${exam.durationMinutes} دقيقة',
                  ),
                  const SizedBox(height: 6),
                  Text(
                    examStatusLabel(exam, now),
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'تعليمات',
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            const _Row(
              icon: Icons.info_outline_rounded,
              text: 'الامتحان محاكاة للمراجعة، ولا يمثل الامتحان الحقيقي بأي صلة.',
            ),
            const _Row(
              icon: Icons.hourglass_bottom_rounded,
              text: 'يبدأ العدّاد عند الضغط على «ابدأ»، ولا يتوقف بالخروج من التطبيق.',
            ),
            const _Row(
              icon: Icons.cloud_done_outlined,
              text: 'تُحفظ إجاباتك أثناء الامتحان، وما لم يُسلَّم عند انتهاء الوقت يُحتسب صفراً.',
            ),
            const _Row(
              icon: Icons.event_busy_outlined,
              text: 'إن لم تبدأ الامتحان في يومه تُحتسب درجته صفراً.',
            ),
            const SizedBox(height: 20),
            action,
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.text});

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
                  .bodyMedium
                  ?.copyWith(color: AppColors.charcoal, height: 1.6),
            ),
          ),
        ],
      ),
    );
  }
}
