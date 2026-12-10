import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_review_questions_page.dart';
import 'admin_widgets.dart';

/// دروس وحدة: إضافة وتعديل وحذف، وفتح أسئلة كل درس.
class AdminLessonsPage extends StatefulWidget {
  const AdminLessonsPage({super.key, required this.book, required this.unit});

  final AdminBook book;
  final AdminUnit unit;

  @override
  State<AdminLessonsPage> createState() => _AdminLessonsPageState();
}

class _AdminLessonsPageState extends State<AdminLessonsPage> {
  final _repo = AdminRepository();
  late Future<List<AdminLesson>> _future;
  List<AdminLesson> _last = const [];

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<AdminLesson>> _load() async {
    final list = await _repo.lessons(widget.unit.id);
    _last = list;
    return list;
  }

  void _reload() => setState(() => _future = _load());

  int get _nextOrder => _last.isEmpty
      ? 1
      : _last.map((l) => l.order).reduce((a, b) => a > b ? a : b) + 1;

  Future<void> _form([AdminLesson? l]) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _LessonForm(
        repo: _repo,
        unitId: widget.unit.id,
        existing: l,
        nextOrder: _nextOrder,
      ),
    );
    if (done == true) _reload();
  }

  Future<void> _delete(AdminLesson l) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف الدرس',
      message: 'سيُحذف الدرس وأسئلته (${l.questionCount} سؤالاً). متابعة؟',
      confirmLabel: 'احذف',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteLesson(l.id);
      _reload();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.unit.title, overflow: TextOverflow.ellipsis)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _form(),
        icon: const Icon(Icons.add),
        label: const Text('درس'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<AdminLesson>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل الدروس',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final list = snap.data!;
            if (list.isEmpty) {
              return const StateView(
                icon: Icons.article_outlined,
                title: 'لا توجد دروس',
                message: 'أضف درساً ثم أضف إليه أسئلة المراجعة.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                for (final l in list) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => AdminReviewQuestionsPage(lesson: l),
                      ));
                      _reload();
                    },
                    child: SoftCard(
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.greyLight,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: Text('${l.order}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(l.title,
                                    style: theme.textTheme.titleSmall
                                        ?.copyWith(
                                            fontWeight: FontWeight.w700)),
                                const SizedBox(height: 6),
                                Wrap(spacing: 6, children: [
                                  AdminTag('${l.questionCount} سؤالاً'),
                                  if (l.page != null)
                                    AdminTag('ص ${l.page}'),
                                  if (!l.isActive) const AdminTag('مخفي'),
                                ]),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (v) =>
                                v == 'e' ? _form(l) : _delete(l),
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'e', child: Text('تعديل')),
                              PopupMenuItem(value: 'd', child: Text('حذف')),
                            ],
                          ),
                        ],
                      ),
                    ),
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

class _LessonForm extends StatefulWidget {
  const _LessonForm({
    required this.repo,
    required this.unitId,
    required this.nextOrder,
    this.existing,
  });

  final AdminRepository repo;
  final String unitId;
  final int nextOrder;
  final AdminLesson? existing;

  @override
  State<_LessonForm> createState() => _LessonFormState();
}

class _LessonFormState extends State<_LessonForm> {
  late final TextEditingController _title;
  late final TextEditingController _order;
  late final TextEditingController _page;
  late bool _active;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _order = TextEditingController(text: '${e?.order ?? widget.nextOrder}');
    _page = TextEditingController(text: e?.page?.toString() ?? '');
    _active = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _order.dispose();
    _page.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final order = int.tryParse(_order.text.trim());
    final pageText = _page.text.trim();
    final page = pageText.isEmpty ? null : int.tryParse(pageText);
    if (title.isEmpty) {
      setState(() => _error = 'اكتب عنوان الدرس');
      return;
    }
    if (order == null || order < 1) {
      setState(() => _error = 'رقم الدرس يجب أن يكون 1 أو أكثر');
      return;
    }
    if (pageText.isNotEmpty && (page == null || page < 1)) {
      setState(() => _error = 'رقم الصفحة غير صحيح');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.saveLesson(
        id: widget.existing?.id,
        unitId: widget.unitId,
        title: title,
        order: order,
        page: page,
        isActive: _active,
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
            Text(widget.existing == null ? 'درس جديد' : 'تعديل الدرس',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'عنوان الدرس'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _order,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'رقم الدرس (الترتيب)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _page,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                  labelText: 'صفحة بداية الدرس في الكتاب (اختياري)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              title: const Text('ظاهر للطلاب'),
            ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
}
