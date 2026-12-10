import 'dart:convert';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_widgets.dart';

/// أسئلة مراجعة درس: عرض بالإجابات الصحيحة، إضافة، تعديل، حذف، واستيراد JSON.
class AdminReviewQuestionsPage extends StatefulWidget {
  const AdminReviewQuestionsPage({super.key, required this.lesson});

  final AdminLesson lesson;

  @override
  State<AdminReviewQuestionsPage> createState() =>
      _AdminReviewQuestionsPageState();
}

class _AdminReviewQuestionsPageState extends State<AdminReviewQuestionsPage> {
  final _repo = AdminRepository();
  late Future<List<AdminReviewQuestion>> _future;

  AdminLesson get _l => widget.lesson;

  @override
  void initState() {
    super.initState();
    _future = _repo.reviewQuestions(_l.id);
  }

  void _reload() => setState(() => _future = _repo.reviewQuestions(_l.id));

  Future<void> _edit([AdminReviewQuestion? q]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _QuestionForm(lessonId: _l.id, existing: q, repo: _repo),
    );
    if (saved == true) _reload();
  }

  Future<void> _delete(AdminReviewQuestion q) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف السؤال',
      message: 'سيُحذف السؤال مع إجابات الطلاب عليه. متابعة؟',
      confirmLabel: 'احذف',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteReviewQuestion(q.id);
      _reload();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  Future<void> _import() async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ImportSheet(lessonId: _l.id, repo: _repo),
    );
    if (done == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_l.title, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'استيراد من JSON',
            onPressed: _import,
            icon: const Icon(Icons.file_upload_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('سؤال'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<AdminReviewQuestion>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل الأسئلة',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final list = snap.data!;
            if (list.isEmpty) {
              return const StateView(
                icon: Icons.quiz_outlined,
                title: 'لا توجد أسئلة',
                message: 'أضف سؤالاً أو استورد ملف JSON.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                Text('${list.length} سؤالاً',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                for (var i = 0; i < list.length; i++) ...[
                  _QuestionCard(
                    index: i + 1,
                    q: list[i],
                    onEdit: () => _edit(list[i]),
                    onDelete: () => _delete(list[i]),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.index,
    required this.q,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final AdminReviewQuestion q;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = q.isTrueFalse ? const ['صح', 'خطأ'] : q.options;
    final correctIndex =
        q.isTrueFalse ? (q.correct == true ? 0 : 1) : q.correct as int;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdminTag('$index', strong: true),
              const SizedBox(width: 6),
              AdminTag(q.isTrueFalse ? 'صح وخطأ' : 'اختيار من متعدد'),
              const Spacer(),
              PopupMenuButton<String>(
                onSelected: (v) => v == 'e' ? onEdit() : onDelete(),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'e', child: Text('تعديل')),
                  PopupMenuItem(value: 'd', child: Text('حذف')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(q.text,
              style: theme.textTheme.bodyLarge
                  ?.copyWith(fontWeight: FontWeight.w600, height: 1.6)),
          const SizedBox(height: 8),
          for (var i = 0; i < labels.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: [
                  Icon(
                    i == correctIndex
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color:
                        i == correctIndex ? AppColors.black : AppColors.grey,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontWeight: i == correctIndex
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (q.explanation != null) ...[
            const SizedBox(height: 6),
            Text('التوضيح: ${q.explanation}',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: AppColors.grey, height: 1.5)),
          ],
        ],
      ),
    );
  }
}

class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.selected,
    required this.onTap,
    required this.child,
  });

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked,
              color: selected ? AppColors.black : AppColors.grey,
            ),
            const SizedBox(width: 10),
            child,
          ],
        ),
      ),
    );
  }
}

class _QuestionForm extends StatefulWidget {
  const _QuestionForm({
    required this.lessonId,
    required this.repo,
    this.existing,
  });

  final String lessonId;
  final AdminRepository repo;
  final AdminReviewQuestion? existing;

  @override
  State<_QuestionForm> createState() => _QuestionFormState();
}

class _QuestionFormState extends State<_QuestionForm> {
  late bool _tf;
  late final TextEditingController _text;
  late final TextEditingController _explanation;
  final List<TextEditingController> _opts = [];
  int _correct = 0;
  bool _tfAnswer = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final q = widget.existing;
    _tf = q?.isTrueFalse ?? false;
    _text = TextEditingController(text: q?.text ?? '');
    _explanation = TextEditingController(text: q?.explanation ?? '');
    final texts = (q != null && !q.isTrueFalse) ? q.options : ['', '', ''];
    for (final t in texts) {
      _opts.add(TextEditingController(text: t));
    }
    if (q != null) {
      if (q.isTrueFalse) {
        _tfAnswer = q.correct == true;
      } else {
        _correct = q.correct as int;
      }
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _explanation.dispose();
    for (final c in _opts) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    final options = _opts.map((c) => c.text.trim()).toList();
    if (text.isEmpty) {
      setState(() => _error = 'اكتب نص السؤال');
      return;
    }
    if (!_tf) {
      if (options.any((o) => o.isEmpty)) {
        setState(() => _error = 'لا تترك خياراً فارغاً (احذفه إن لم تحتجه)');
        return;
      }
      if (options.toSet().length != options.length) {
        setState(() => _error = 'يوجد خياران متطابقان');
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.saveReviewQuestion(
        lessonId: widget.lessonId,
        id: widget.existing?.id,
        isTrueFalse: _tf,
        text: text,
        options: options,
        correct: _tf ? _tfAnswer : _correct,
        explanation: _explanation.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = arabicError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'سؤال جديد' : 'تعديل السؤال',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('اختيار من متعدد')),
                ButtonSegment(value: true, label: Text('صح وخطأ')),
              ],
              selected: {_tf},
              onSelectionChanged: (s) => setState(() => _tf = s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'نص السؤال'),
            ),
            const SizedBox(height: 12),
            if (_tf) ...[
              _PickRow(
                selected: _tfAnswer,
                onTap: () => setState(() => _tfAnswer = true),
                child: const Text('الإجابة الصحيحة: صح'),
              ),
              _PickRow(
                selected: !_tfAnswer,
                onTap: () => setState(() => _tfAnswer = false),
                child: const Text('الإجابة الصحيحة: خطأ'),
              ),
            ] else ...[
              for (var i = 0; i < _opts.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => setState(() => _correct = i),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            _correct == i
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked,
                            color: _correct == i
                                ? AppColors.black
                                : AppColors.grey,
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: _opts[i],
                          decoration:
                              InputDecoration(labelText: 'الخيار ${i + 1}'),
                        ),
                      ),
                      if (_opts.length > 2)
                        IconButton(
                          onPressed: () => setState(() {
                            _opts.removeAt(i).dispose();
                            if (_correct >= _opts.length) {
                              _correct = _opts.length - 1;
                            } else if (_correct > i) {
                              _correct--;
                            }
                          }),
                          icon: const Icon(Icons.close_rounded),
                        ),
                    ],
                  ),
                ),
              if (_opts.length < 6)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _opts.add(TextEditingController())),
                    icon: const Icon(Icons.add),
                    label: const Text('إضافة خيار'),
                  ),
                ),
              const Text('الدائرة المعلّمة هي الإجابة الصحيحة.',
                  style: TextStyle(color: AppColors.grey, fontSize: 12)),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _explanation,
              minLines: 1,
              maxLines: 3,
              decoration:
                  const InputDecoration(labelText: 'توضيح الإجابة (اختياري)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportSheet extends StatefulWidget {
  const _ImportSheet({required this.lessonId, required this.repo});

  final String lessonId;
  final AdminRepository repo;

  @override
  State<_ImportSheet> createState() => _ImportSheetState();
}

class _ImportSheetState extends State<_ImportSheet> {
  final _json = TextEditingController();
  bool _replace = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _json.dispose();
    super.dispose();
  }

  List<dynamic> _extract(dynamic data) {
    if (data is List) return data;
    if (data is Map && data['questions'] is List) {
      return data['questions'] as List;
    }
    throw const FormatException('shape');
  }

  Future<void> _run() async {
    final raw = _json.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'الصق محتوى JSON أو اختر الملف أولاً');
      return;
    }
    final List<dynamic> questions;
    try {
      questions = _extract(jsonDecode(raw));
    } catch (_) {
      setState(() => _error = 'تعذر قراءة JSON. الصق مصفوفة أسئلة كاملة.');
      return;
    }
    if (_replace) {
      final ok = await confirmDialog(
        context,
        title: 'استبدال الأسئلة',
        message:
            'ستُحذف أسئلة هذا الدرس الحالية مع إجابات الطلاب عليها. متابعة؟',
        confirmLabel: 'استبدل',
      );
      if (!ok) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final n = await widget.repo
          .importReviewQuestions(widget.lessonId, questions, replace: _replace);
      if (!mounted) return;
      showAdminInfo(context, 'تم استيراد $n سؤالاً');
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = arabicError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('استيراد أسئلة من JSON',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'مصفوفة أسئلة بصيغة ملف الوحدة (type وquestion وoptions وcorrect_option_id).',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
            ),
            const SizedBox(height: 12),
            PickJsonButton(controller: _json),
            const SizedBox(height: 12),
            TextField(
              controller: _json,
              minLines: 6,
              maxLines: 10,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 12),
              decoration: const InputDecoration(
                hintText: '[ { "type": "single_choice", "question": "...", ... } ]',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _replace,
              onChanged: (v) => setState(() => _replace = v),
              title: const Text('استبدال الأسئلة الحالية'),
              subtitle: const Text('إن أُطفئ تُضاف الأسئلة بعد الموجودة.'),
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _run,
              child: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('استيراد'),
            ),
          ],
        ),
      ),
    );
  }
}
