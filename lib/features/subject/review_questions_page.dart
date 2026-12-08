import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';

/// أسئلة مراجعة درس واحد: سؤال بعد سؤال مع تصحيح فوري وشرح، ثم ملخص النتيجة.
/// تُخلط الأسئلة والخيارات في كل محاولة، والتصحيح يتم في الخادم.
class ReviewQuestionsPage extends StatefulWidget {
  const ReviewQuestionsPage({super.key, required this.lesson});

  final LessonItem lesson;

  @override
  State<ReviewQuestionsPage> createState() => _ReviewQuestionsPageState();
}

class _ReviewQuestionsPageState extends State<ReviewQuestionsPage> {
  final _repo = StudentRepository();
  final _rng = Random();

  bool _loading = true;
  Object? _error;
  String? _attemptId;
  List<QuizQuestion> _questions = [];

  int _index = 0;
  int _correct = 0;
  Object? _selected;
  AnswerFeedback? _feedback;
  bool _busy = false;
  ReviewResult? _result;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final loaded = await _repo.fetchLessonQuestions(widget.lesson.id);
      if (loaded.isEmpty) {
        if (!mounted) return;
        setState(() {
          _questions = [];
          _loading = false;
        });
        return;
      }
      final attempt = await _repo.startReviewAttempt(widget.lesson.id);
      final shuffled = loaded.map((q) {
        // صح/خطأ يبقى بترتيبه الطبيعي، وغيره تُخلط خياراته.
        final options = List<QuizOption>.of(q.options);
        if (!q.isTrueFalse) options.shuffle(_rng);
        return QuizQuestion(
          id: q.id,
          text: q.text,
          options: options,
          isTrueFalse: q.isTrueFalse,
        );
      }).toList()
        ..shuffle(_rng);
      if (!mounted) return;
      setState(() {
        _attemptId = attempt;
        _questions = shuffled;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  void _restart() {
    setState(() {
      _loading = true;
      _error = null;
      _index = 0;
      _correct = 0;
      _selected = null;
      _feedback = null;
      _result = null;
      _attemptId = null;
    });
    _start();
  }

  void _toast(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(arabicError(e))));
  }

  Future<void> _answer(QuizOption option) async {
    if (_feedback != null || _busy) return;
    final question = _questions[_index];
    setState(() {
      _selected = option.value;
      _busy = true;
    });
    try {
      final fb = await _repo.answerReviewQuestion(
        _attemptId!,
        question.id,
        option.value,
      );
      if (!mounted) return;
      setState(() {
        _feedback = fb;
        if (fb.isCorrect) _correct++;
      });
    } catch (e) {
      if (mounted) setState(() => _selected = null);
      _toast(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _next() async {
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _selected = null;
        _feedback = null;
      });
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await _repo.completeReviewAttempt(_attemptId!);
      if (mounted) setState(() => _result = r);
    } catch (e) {
      _toast(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.lesson.title)),
      body: SafeArea(child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return StateView(
        icon: Icons.wifi_off_rounded,
        title: 'تعذر تحميل الأسئلة',
        message: arabicError(_error!),
        actionLabel: 'إعادة المحاولة',
        onAction: _restart,
      );
    }
    if (_questions.isEmpty) {
      return const StateView(
        icon: Icons.quiz_outlined,
        title: 'لا توجد أسئلة لهذا الدرس بعد',
        message: 'ستظهر الأسئلة هنا بعد إضافتها.',
      );
    }
    if (_result != null) return _Summary(result: _result!, onRetry: _restart);
    return _buildQuestion();
  }

  Widget _buildQuestion() {
    final theme = Theme.of(context);
    final q = _questions[_index];
    final fb = _feedback;
    final isLast = _index == _questions.length - 1;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Text(
              'السؤال ${_index + 1} من ${_questions.length}',
              style:
                  theme.textTheme.labelLarge?.copyWith(color: AppColors.grey),
            ),
            const Spacer(),
            Text(
              'الصحيح: $_correct',
              style:
                  theme.textTheme.labelLarge?.copyWith(color: AppColors.grey),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: (_index + (fb != null ? 1 : 0)) / _questions.length,
            minHeight: 6,
            backgroundColor: AppColors.greyLight,
            color: AppColors.black,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          q.text,
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700, height: 1.8),
        ),
        const SizedBox(height: 16),
        for (final o in q.options) ...[
          _OptionTile(
            label: o.label,
            state: _stateOf(o, fb),
            onTap: (_busy || fb != null) ? null : () => _answer(o),
          ),
          const SizedBox(height: 10),
        ],
        if (fb != null) ...[
          const SizedBox(height: 6),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      fb.isCorrect
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: fb.isCorrect ? AppColors.black : AppColors.error,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      fb.isCorrect ? 'إجابة صحيحة' : 'إجابة خاطئة',
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                if (fb.explanation != null && fb.explanation!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    fb.explanation!,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.charcoal, height: 1.7),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _next,
            child: Text(isLast ? 'إنهاء الدرس' : 'التالي'),
          ),
        ],
      ],
    );
  }

  _OptionState _stateOf(QuizOption o, AnswerFeedback? fb) {
    if (fb == null) {
      return o.value == _selected ? _OptionState.pending : _OptionState.idle;
    }
    if (o.value == fb.correctAnswer) return _OptionState.correct;
    if (o.value == _selected) return _OptionState.wrong;
    return _OptionState.dimmed;
  }
}

enum _OptionState { idle, pending, correct, wrong, dimmed }

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.label,
    required this.state,
    required this.onTap,
  });

  final String label;
  final _OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color border;
    final double width;
    switch (state) {
      case _OptionState.correct:
        border = AppColors.black;
        width = 2.5;
      case _OptionState.wrong:
        border = AppColors.error;
        width = 2.5;
      case _OptionState.pending:
        border = AppColors.charcoal;
        width = 1.5;
      case _OptionState.idle:
      case _OptionState.dimmed:
        border = AppColors.grey.withAlpha(60);
        width = 1;
    }

    return Opacity(
      opacity: state == _OptionState.dimmed ? 0.55 : 1,
      child: Material(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: width),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context)
                        .textTheme
                        .bodyLarge
                        ?.copyWith(height: 1.6),
                  ),
                ),
                if (state == _OptionState.correct)
                  const Icon(Icons.check_circle_rounded,
                      color: AppColors.black),
                if (state == _OptionState.wrong)
                  const Icon(Icons.cancel_rounded, color: AppColors.error),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.result, required this.onRetry});

  final ReviewResult result;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events_outlined,
                size: 72, color: AppColors.charcoal),
            const SizedBox(height: 16),
            Text(
              'أنهيت الدرس',
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              '${result.correct} من ${result.total}',
              style: theme.textTheme.displaySmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              '${result.score.round()}%',
              style:
                  theme.textTheme.titleMedium?.copyWith(color: AppColors.grey),
            ),
            const SizedBox(height: 8),
            Text(
              'هذه نتيجة مراجعة، ولا تدخل في الامتحان الرسمي أو الترتيب.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: AppColors.grey, height: 1.7),
            ),
            const SizedBox(height: 28),
            FilledButton(onPressed: onRetry, child: const Text('إعادة الدرس')),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('العودة إلى الدروس'),
            ),
          ],
        ),
      ),
    );
  }
}
