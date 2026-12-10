import 'dart:convert';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_widgets.dart';

/// أسئلة امتحان مادة في دورة: عرض بالإجابات الصحيحة، إضافة، تعديل، حذف، واستيراد JSON.
class AdminExamQuestionsPage extends StatefulWidget {
  const AdminExamQuestionsPage({super.key, required this.subject});

  final AdminExamSubject subject;

  @override
  State<AdminExamQuestionsPage> createState() => _AdminExamQuestionsPageState();
}

class _AdminExamQuestionsPageState extends State<AdminExamQuestionsPage> {
  final _repo = AdminRepository();
  late Future<List<AdminQuestion>> _future;

  AdminExamSubject get _s => widget.subject;
  bool get _locked => _s.attemptsCount > 0;

  @override
  void initState() {
    super.initState();
    _future = _repo.questions(_s.id);
  }

  void _reload() => setState(() => _future = _repo.questions(_s.id));

  Future<void> _edit([AdminQuestion? q]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _QuestionForm(essId: _s.id, existing: q, repo: _repo),
    );
    if (saved == true) _reload();
  }

  Future<void> _delete(AdminQuestion q) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف السؤال',
      message: 'سيُحذف السؤال رقم ${q.number} ويُعاد ترقيم الباقي.',
      confirmLabel: 'احذف',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteQuestion(q.id);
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
      builder: (_) => _ImportSheet(essId: _s.id, repo: _repo),
    );
    if (done == true) _reload();
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('أسئلة ${_s.subjectName}'),
        actions: [
          IconButton(
            tooltip: 'استيراد من JSON',
            onPressed: _locked ? null : _import,
            icon: const Icon(Icons.file_upload_outlined),
          ),
        ],
      ),
      floatingActionButton: _locked
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text('سؤال'),
            ),
      body: SafeArea(
        child: FutureBuilder<List<AdminQuestion>>(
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
            final total = list.fold<double>(0, (a, q) => a + q.mark);
            final ok = list.isNotEmpty && (total - 100).abs() < 0.01;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                SoftCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${list.length} سؤالاً، المجموع ${_fmt(total)} من 100',
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              ok
                                  ? 'جاهز: مجموع الدرجات 100.'
                                  : 'مجموع درجات الأسئلة يجب أن يساوي 100 ليكون الامتحان جاهزاً.',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.grey),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        ok ? Icons.check_circle_rounded : Icons.error_outline,
                        color: ok ? AppColors.black : AppColors.grey,
                      ),
                    ],
                  ),
                ),
                if (_locked) ...[
                  const SizedBox(height: 10),
                  Text(
                    'بدأ طلاب هذا الامتحان، فالتعديل مغلق.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey),
                  ),
                ],
                const SizedBox(height: 12),
                if (list.isEmpty)
                  const SizedBox(
                    height: 260,
                    child: StateView(
                      icon: Icons.quiz_outlined,
                      title: 'لا توجد أسئلة',
                      message: 'أضف سؤالاً أو استورد ملف JSON.',
                    ),
                  ),
                for (final q in list) ...[
                  _QuestionCard(
                    q: q,
                    mark: _fmt(q.mark),
                    locked: _locked,
                    onEdit: () => _edit(q),
                    onDelete: () => _delete(q),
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
    required this.q,
    required this.mark,
    required this.locked,
    required this.onEdit,
    required this.onDelete,
  });

  final AdminQuestion q;
  final String mark;
  final bool locked;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labels = q.isTrueFalse ? const ['صح', 'خطأ'] : q.options;
    final correctIndex = q.isTrueFalse ? (q.correct == true ? 0 : 1) : q.correct as int;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AdminTag('${q.number}', strong: true),
              const SizedBox(width: 6),
              AdminTag(q.isTrueFalse ? 'صح وخطأ' : 'اختيار من متعدد'),
              const SizedBox(width: 6),
              AdminTag('$mark درجة'),
              const Spacer(),
              if (!locked)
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
        ],
      ),
    );
  }
}

/// نموذج إضافة/تعديل سؤال.
class _QuestionForm extends StatefulWidget {
  const _QuestionForm({
    required this.essId,
    required this.repo,
    this.existing,
  });

  final String essId;
  final AdminRepository repo;
  final AdminQuestion? existing;

  @override
  State<_QuestionForm> createState() => _QuestionFormState();
}

class _QuestionFormState extends State<_QuestionForm> {
  late bool _tf;
  late final TextEditingController _text;
  late final TextEditingController _mark;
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
    _mark = TextEditingController(
        text: q == null ? '5' : q.mark.toString().replaceAll(RegExp(r'\.0+$'), ''));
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
    _mark.dispose();
    for (final c in _opts) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final text = _text.text.trim();
    final mark = double.tryParse(_mark.text.trim().replaceAll('٫', '.'));
    final options = _opts.map((c) => c.text.trim()).toList();
    if (text.isEmpty) {
      setState(() => _error = 'اكتب نص السؤال');
      return;
    }
    if (mark == null || mark <= 0) {
      setState(() => _error = 'اكتب درجة صحيحة أكبر من صفر');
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
      await widget.repo.saveQuestion(
        essId: widget.essId,
        id: widget.existing?.id,
        isTrueFalse: _tf,
        text: text,
        options: options,
        correct: _tf ? _tfAnswer : _correct,
        mark: mark,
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
              controller: _mark,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'الدرجة'),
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

/// استيراد أسئلة من JSON بصيغة ملف الوحدة (مصفوفة أسئلة، أو ملف وحدة كامل).
class _ImportSheet extends StatefulWidget {
  const _ImportSheet({required this.essId, required this.repo});

  final String essId;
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

  /// يقبل: مصفوفة أسئلة، أو {"questions":[..]}، أو ملف وحدة unit.lessons[].questions[].
  List<dynamic> _extract(dynamic data) {
    if (data is List) return data;
    if (data is Map) {
      if (data['questions'] is List) return data['questions'] as List;
      final lessons = (data['unit'] is Map ? data['unit']['lessons'] : null);
      if (lessons is List) {
        return [
          for (final l in lessons)
            if (l is Map && l['questions'] is List) ...(l['questions'] as List),
        ];
      }
    }
    throw const FormatException('shape');
  }

  Future<void> _run() async {
    final raw = _json.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = 'الصق محتوى ملف JSON أولاً');
      return;
    }
    final List<dynamic> questions;
    try {
      questions = _extract(jsonDecode(raw));
    } catch (_) {
      setState(() => _error =
          'تعذر قراءة JSON. الصق مصفوفة أسئلة أو ملف الوحدة كاملاً بلا نقص.');
      return;
    }
    if (_replace) {
      final ok = await confirmDialog(
        context,
        title: 'استبدال الأسئلة',
        message: 'ستُحذف أسئلة هذه المادة الحالية وتُستبدل بالمستوردة. متابعة؟',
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
          .importQuestions(widget.essId, questions, replace: _replace);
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
              'الصق مصفوفة أسئلة بصيغة ملف الوحدة نفسها. إن لم تحدد "mark" لكل سؤال '
              'تُوزَّع 100 درجة بالتساوي. الإجابة الصحيحة تُحدد بـ correct_option_id.',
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
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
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
