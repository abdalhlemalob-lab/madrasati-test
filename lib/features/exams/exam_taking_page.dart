import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/format.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';
import 'exam_result_page.dart';

/// صفحة أداء الامتحان: سؤال واحد في كل مرة، حفظ فوري للإجابات،
/// وعدّاد يعتمد وقت الخادم، وتسليم تلقائي عند انتهاء الوقت.
class ExamTakingPage extends StatefulWidget {
  const ExamTakingPage({
    super.key,
    required this.exam,
    required this.attemptId,
    required this.expiresAt,
  });

  final ExamItem exam;
  final String attemptId;
  final DateTime expiresAt;

  @override
  State<ExamTakingPage> createState() => _ExamTakingPageState();
}

class _ExamTakingPageState extends State<ExamTakingPage> {
  final _repo = StudentRepository();

  bool _loading = true;
  Object? _error;
  List<QuizQuestion> _questions = const [];
  final Map<String, Object> _answers = {};
  final Set<String> _unsaved = {};
  Duration _offset = Duration.zero;
  Duration _remaining = Duration.zero;
  int _index = 0;
  Timer? _timer;
  bool _submitting = false;
  bool _autoSubmitted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime get _serverNow => DateTime.now().toUtc().add(_offset);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final offset = await _repo.fetchServerOffset();
      final questions = await _repo.fetchExamQuestions(widget.attemptId);
      final saved = await _repo.fetchSavedExamAnswers(widget.attemptId);
      if (!mounted) return;
      setState(() {
        _offset = offset;
        _questions = questions;
        _answers
          ..clear()
          ..addAll(saved);
        _loading = false;
      });
      _updateRemaining();
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  void _updateRemaining() {
    final left = widget.expiresAt.difference(_serverNow);
    _remaining = left.isNegative ? Duration.zero : left;
  }

  void _tick() {
    if (!mounted) return;
    setState(_updateRemaining);
    if (_remaining == Duration.zero && !_autoSubmitted && !_submitting) {
      _autoSubmitted = true;
      _submit(auto: true);
    }
  }

  void _toast(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(arabicError(e))));
  }

  Future<void> _select(QuizQuestion q, QuizOption o) async {
    if (_submitting) return;
    setState(() {
      _answers[q.id] = o.value;
      _unsaved.add(q.id);
    });
    try {
      await _repo.saveExamAnswer(widget.attemptId, q.id, o.value);
      _unsaved.remove(q.id);
    } catch (_) {
      // تبقى الإجابة محلياً ونعيد حفظها عند التسليم.
    }
  }

  Future<void> _flushUnsaved() async {
    for (final id in _unsaved.toList()) {
      final v = _answers[id];
      if (v == null) continue;
      try {
        await _repo.saveExamAnswer(widget.attemptId, id, v);
        _unsaved.remove(id);
      } catch (_) {
        // نكمل التسليم؛ الخادم يحتسب المحفوظ فقط.
      }
    }
  }

  Future<void> _confirmSubmit() async {
    final unanswered = _questions.length - _answers.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسليم الامتحان'),
        content: Text(
          unanswered > 0
              ? 'لم تجب عن $unanswered من ${_questions.length} سؤالاً. '
                  'بعد التسليم لا يمكنك التعديل. هل تريد التسليم؟'
              : 'بعد التسليم لا يمكنك التعديل. هل تريد التسليم؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('سلّم'),
          ),
        ],
      ),
    );
    if (ok == true) await _submit();
  }

  Future<void> _submit({bool auto = false}) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await _flushUnsaved();
      final status = await _repo.submitExam(widget.attemptId);
      if (!mounted) return;
      _timer?.cancel();
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ExamResultPage(
            exam: widget.exam,
            expired: auto || status == 'expired',
          ),
        ),
      );
    } catch (e) {
      _toast(e);
      if (mounted) {
        setState(() {
          _submitting = false;
          // يسمح بإعادة المحاولة التلقائية في الثانية التالية.
          _autoSubmitted = false;
        });
      }
    }
  }

  Future<bool> _confirmExit() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الخروج من الامتحان'),
        content: const Text(
          'العدّاد لا يتوقف عند الخروج. يمكنك العودة ومتابعة الامتحان ما دام '
          'الوقت قائماً. هل تريد الخروج؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('البقاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _showGrid() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: GridView.builder(
            shrinkWrap: true,
            itemCount: _questions.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemBuilder: (_, i) {
              final answered = _answers.containsKey(_questions[i].id);
              final current = i == _index;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _index = i);
                },
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: answered ? AppColors.black : AppColors.greyLight,
                    borderRadius: BorderRadius.circular(12),
                    border: current
                        ? Border.all(color: AppColors.black, width: 2)
                        : null,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: answered ? AppColors.white : AppColors.charcoal,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.exam.subjectName)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.exam.subjectName)),
        body: StateView(
          icon: Icons.wifi_off_rounded,
          title: 'تعذر تحميل الامتحان',
          message: arabicError(_error!),
          actionLabel: 'إعادة المحاولة',
          onAction: _load,
        ),
      );
    }
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.exam.subjectName)),
        body: const StateView(
          icon: Icons.help_outline_rounded,
          title: 'لا توجد أسئلة في هذا الامتحان',
        ),
      );
    }

    final theme = Theme.of(context);
    final q = _questions[_index];
    final selected = _answers[q.id];
    final isLast = _index == _questions.length - 1;
    final low = _remaining.inSeconds <= 300;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _submitting) return;
        final nav = Navigator.of(context);
        if (await _confirmExit()) nav.pop();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.exam.subjectName),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: low ? AppColors.black : AppColors.greyLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    formatCountdown(_remaining),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: low ? AppColors.white : AppColors.black,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              LinearProgressIndicator(
                value: (_index + 1) / _questions.length,
                minHeight: 4,
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  children: [
                    Row(
                      children: [
                        Text(
                          'السؤال ${_index + 1} من ${_questions.length}',
                          style: theme.textTheme.labelLarge
                              ?.copyWith(color: AppColors.grey),
                        ),
                        const Spacer(),
                        TextButton.icon(
                          onPressed: _showGrid,
                          icon: const Icon(Icons.grid_view_rounded, size: 18),
                          label: Text(
                              'المجاب ${_answers.length}/${_questions.length}'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      q.text,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700, height: 1.7),
                    ),
                    const SizedBox(height: 16),
                    for (final o in q.options) ...[
                      _Option(
                        label: o.label,
                        selected: selected != null && selected == o.value,
                        onTap: () => _select(q, o),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _index == 0 || _submitting
                            ? null
                            : () => setState(() => _index--),
                        child: const Text('السابق'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: isLast
                          ? FilledButton(
                              onPressed: _submitting ? null : _confirmSubmit,
                              child: _submitting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2),
                                    )
                                  : const Text('تسليم'),
                            )
                          : FilledButton(
                              onPressed: _submitting
                                  ? null
                                  : () => setState(() => _index++),
                              child: const Text('التالي'),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppColors.black : AppColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.black : AppColors.greyLight,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            height: 1.6,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.white : AppColors.charcoal,
          ),
        ),
      ),
    );
  }
}
