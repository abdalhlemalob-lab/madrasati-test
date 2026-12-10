import 'dart:convert';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_lessons_page.dart';
import 'admin_widgets.dart';

/// وحدات كتاب: إضافة وتعديل وحذف، واستيراد وحدة كاملة من ملف JSON.
class AdminUnitsPage extends StatefulWidget {
  const AdminUnitsPage({super.key, required this.book});

  final AdminBook book;

  @override
  State<AdminUnitsPage> createState() => _AdminUnitsPageState();
}

class _AdminUnitsPageState extends State<AdminUnitsPage> {
  final _repo = AdminRepository();
  late Future<List<AdminUnit>> _future;
  List<AdminUnit> _last = const [];

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<AdminUnit>> _load() async {
    final list = await _repo.units(widget.book.id);
    _last = list;
    return list;
  }

  void _reload() => setState(() => _future = _load());

  int get _nextOrder =>
      _last.isEmpty ? 1 : _last.map((u) => u.order).reduce((a, b) => a > b ? a : b) + 1;

  Future<void> _form([AdminUnit? u]) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _UnitForm(
        repo: _repo,
        bookId: widget.book.id,
        existing: u,
        nextOrder: _nextOrder,
      ),
    );
    if (done == true) _reload();
  }

  Future<void> _delete(AdminUnit u) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف الوحدة',
      message:
          'ستُحذف الوحدة ودروسها وكل أسئلة مراجعتها (${u.questionCount} سؤالاً). متابعة؟',
      confirmLabel: 'احذف',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteUnit(u.id);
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
      builder: (_) => _UnitImportSheet(
        repo: _repo,
        bookId: widget.book.id,
        nextOrder: _nextOrder,
      ),
    );
    if (done == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.book.title),
        actions: [
          IconButton(
            tooltip: 'استيراد وحدة من JSON',
            onPressed: _import,
            icon: const Icon(Icons.file_upload_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _form(),
        icon: const Icon(Icons.add),
        label: const Text('وحدة'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<AdminUnit>>(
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
            final list = snap.data!;
            if (list.isEmpty) {
              return const StateView(
                icon: Icons.folder_open_outlined,
                title: 'لا توجد وحدات',
                message: 'أضف وحدة، أو استورد ملف JSON كاملاً بدروسه وأسئلته.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                for (final u in list) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) =>
                            AdminLessonsPage(book: widget.book, unit: u),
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
                            child: Text('${u.order}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(u.title,
                                    style: theme.textTheme.titleSmall
                                        ?.copyWith(
                                            fontWeight: FontWeight.w700)),
                                const SizedBox(height: 6),
                                Wrap(spacing: 6, children: [
                                  AdminTag('${u.lessonCount} دروس'),
                                  AdminTag('${u.questionCount} سؤالاً'),
                                  if (!u.isActive) const AdminTag('مخفية'),
                                ]),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            onSelected: (v) =>
                                v == 'e' ? _form(u) : _delete(u),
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

class _UnitForm extends StatefulWidget {
  const _UnitForm({
    required this.repo,
    required this.bookId,
    required this.nextOrder,
    this.existing,
  });

  final AdminRepository repo;
  final String bookId;
  final int nextOrder;
  final AdminUnit? existing;

  @override
  State<_UnitForm> createState() => _UnitFormState();
}

class _UnitFormState extends State<_UnitForm> {
  late final TextEditingController _title;
  late final TextEditingController _order;
  late bool _active;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _order = TextEditingController(text: '${e?.order ?? widget.nextOrder}');
    _active = e?.isActive ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final order = int.tryParse(_order.text.trim());
    if (title.isEmpty) {
      setState(() => _error = 'اكتب عنوان الوحدة');
      return;
    }
    if (order == null || order < 1) {
      setState(() => _error = 'رقم الوحدة يجب أن يكون 1 أو أكثر');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.saveUnit(
        id: widget.existing?.id,
        bookId: widget.bookId,
        title: title,
        order: order,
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
            Text(widget.existing == null ? 'وحدة جديدة' : 'تعديل الوحدة',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'عنوان الوحدة'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _order,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'رقم الوحدة (الترتيب)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (v) => setState(() => _active = v),
              title: const Text('ظاهرة للطلاب'),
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

class _UnitImportSheet extends StatefulWidget {
  const _UnitImportSheet({
    required this.repo,
    required this.bookId,
    required this.nextOrder,
  });

  final AdminRepository repo;
  final String bookId;
  final int nextOrder;

  @override
  State<_UnitImportSheet> createState() => _UnitImportSheetState();
}

class _UnitImportSheetState extends State<_UnitImportSheet> {
  final _json = TextEditingController();
  late final TextEditingController _order;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _order = TextEditingController(text: '${widget.nextOrder}');
  }

  @override
  void dispose() {
    _json.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final order = int.tryParse(_order.text.trim());
    if (order == null || order < 1) {
      setState(() => _error = 'رقم الوحدة يجب أن يكون 1 أو أكثر');
      return;
    }
    Map<String, dynamic> unit;
    try {
      final data = jsonDecode(_json.text.trim());
      if (data is! Map) throw const FormatException('shape');
      final u = data['unit'] ?? data;
      if (u is! Map) throw const FormatException('shape');
      unit = Map<String, dynamic>.from(u);
    } catch (_) {
      setState(() =>
          _error = 'تعذر قراءة JSON. الصق ملف الوحدة كاملاً بلا نقص.');
      return;
    }
    final exists = order < widget.nextOrder;
    if (exists) {
      final ok = await confirmDialog(
        context,
        title: 'وحدة موجودة',
        message:
            'إن كان رقم الوحدة $order موجوداً فستُحدَّث، وتُستبدل أسئلة دروسها بالمستوردة. متابعة؟',
        confirmLabel: 'متابعة',
      );
      if (!ok) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.repo.importUnit(widget.bookId, order, unit);
      if (!mounted) return;
      showAdminInfo(context,
          'تم الاستيراد: ${r['lessons']} دروس، ${r['questions']} سؤالاً');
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
            Text('استيراد وحدة من JSON',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'الصق ملف الوحدة كاملاً (unit.lessons[].questions[]). تُنشأ الوحدة '
              'ودروسها وأسئلتها، ويُعاد الاستيراد بأمان.',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _order,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'رقم الوحدة'),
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
                hintText: '{ "unit": { "title": "...", "lessons": [ ... ] } }',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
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
