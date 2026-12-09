import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../data/repositories/student_repository.dart';

/// نتيجة امتحان مادة. قد تتأخر النتيجة لحظات بعد التسليم، فنعيد السؤال.
class ExamResultPage extends StatefulWidget {
  const ExamResultPage({
    super.key,
    required this.exam,
    required this.expired,
  });

  final ExamItem exam;
  final bool expired;

  @override
  State<ExamResultPage> createState() => _ExamResultPageState();
}

class _ExamResultPageState extends State<ExamResultPage> {
  final _repo = StudentRepository();
  ExamResult? _result;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      ExamResult? r;
      for (var i = 0; i < 4 && r == null; i++) {
        r = await _repo.fetchExamResult(widget.exam.id);
        if (r == null) await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted) return;
      }
      setState(() {
        _result = r;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = _result;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(arabicError(_error!), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    } else if (r == null) {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.hourglass_bottom_rounded, size: 48),
          const SizedBox(height: 12),
          Text(
            'تم تسليم امتحانك، والنتيجة قيد الحساب.',
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'ستظهر في تبويب الامتحانات عند اعتمادها.',
            style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          TextButton(onPressed: _load, child: const Text('تحديث')),
        ],
      );
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.exam.subjectName,
            style: theme.textTheme.titleMedium?.copyWith(color: AppColors.grey),
          ),
          const SizedBox(height: 12),
          Text(
            '${r.score.round()}',
            style: theme.textTheme.displayLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          Text('من 100', style: theme.textTheme.titleMedium),
          if (r.correctCount != null) ...[
            const SizedBox(height: 12),
            Text(
              'عدد الإجابات الصحيحة: ${r.correctCount}',
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (widget.expired) ...[
            const SizedBox(height: 12),
            Text(
              'انتهى الوقت قبل التسليم اليدوي.',
              style:
                  theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
            ),
          ],
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('النتيجة'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: SoftCard(
                    padding: const EdgeInsets.all(28),
                    child: SizedBox(width: double.infinity, child: body),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'الامتحان محاكاة للمراجعة ولا يمثل الامتحان الرسمي.',
                style:
                    theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () =>
                      Navigator.of(context).popUntil((r) => r.isFirst),
                  child: const Text('العودة إلى الامتحانات'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
