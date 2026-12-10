import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_units_page.dart';
import 'admin_widgets.dart';

class _BooksData {
  const _BooksData(this.subjects, this.books);
  final List<AdminSubject> subjects;
  final Map<String, List<AdminBook>> books;
}

/// المواد وكتبها: إضافة كتاب (رفع PDF)، تعديل، إخفاء، حذف، وفتح وحداته.
class AdminBooksPage extends StatefulWidget {
  const AdminBooksPage({super.key});

  @override
  State<AdminBooksPage> createState() => _AdminBooksPageState();
}

class _AdminBooksPageState extends State<AdminBooksPage> {
  final _repo = AdminRepository();
  late Future<_BooksData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_BooksData> _load() async {
    final subjects = await _repo.subjects();
    final lists = await Future.wait(subjects.map((s) => _repo.books(s.id)));
    return _BooksData(subjects, {
      for (var i = 0; i < subjects.length; i++) subjects[i].id: lists[i],
    });
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _add(AdminSubject s) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AddBookSheet(subject: s, repo: _repo),
    );
    if (done == true) _reload();
  }

  Future<void> _edit(AdminBook b) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _EditBookSheet(book: b, repo: _repo),
    );
    if (done == true) _reload();
  }

  Future<void> _delete(AdminBook b) async {
    final ok = await confirmDialog(
      context,
      title: 'حذف الكتاب',
      message:
          'سيُحذف الكتاب وملفه ووحداته ودروسه وكل أسئلة مراجعته. لا يمكن التراجع. متابعة؟',
      confirmLabel: 'احذف',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteBook(b);
      _reload();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الكتب والوحدات')),
      body: SafeArea(
        child: FutureBuilder<_BooksData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل الكتب',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final d = snap.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                for (final s in d.subjects) ...[
                  SoftCard(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.name,
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => _add(s),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('كتاب'),
                            ),
                          ],
                        ),
                        if ((d.books[s.id] ?? const []).isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'لا توجد كتب',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.grey),
                            ),
                          ),
                        for (final b in d.books[s.id] ?? const <AdminBook>[])
                          InkWell(
                            onTap: () async {
                              await Navigator.of(context)
                                  .push(MaterialPageRoute<void>(
                                builder: (_) => AdminUnitsPage(book: b),
                              ));
                              _reload();
                            },
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  const Icon(Icons.menu_book_outlined,
                                      size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(b.title,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w600)),
                                        if (!b.isActive)
                                          const AdminTag('مخفي'),
                                      ],
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    onSelected: (v) {
                                      if (v == 'u') {
                                        Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                          builder: (_) =>
                                              AdminUnitsPage(book: b),
                                        ));
                                      } else if (v == 'e') {
                                        _edit(b);
                                      } else {
                                        _delete(b);
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                          value: 'u', child: Text('الوحدات')),
                                      PopupMenuItem(
                                          value: 'e',
                                          child: Text('تعديل الاسم والظهور')),
                                      PopupMenuItem(
                                          value: 'd', child: Text('حذف')),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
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

class _AddBookSheet extends StatefulWidget {
  const _AddBookSheet({required this.subject, required this.repo});
  final AdminSubject subject;
  final AdminRepository repo;

  @override
  State<_AddBookSheet> createState() => _AddBookSheetState();
}

class _AddBookSheetState extends State<_AddBookSheet> {
  final _title = TextEditingController();
  String? _path;
  String? _fileName;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      final f = res?.files.single;
      if (f == null || f.path == null) return;
      setState(() {
        _path = f.path;
        _fileName = f.name;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = 'تعذر فتح منتقي الملفات');
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'اكتب اسم الكتاب');
      return;
    }
    if (_path == null) {
      setState(() => _error = 'اختر ملف PDF');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo
          .addBook(subject: widget.subject, title: title, localPath: _path!);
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
            Text('إضافة كتاب إلى ${widget.subject.name}',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'اسم الكتاب'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pick,
              icon: const Icon(Icons.attach_file_rounded),
              label: Text(_fileName ?? 'اختيار ملف PDF'),
            ),
            const SizedBox(height: 6),
            const Text(
              'الحد الأقصى لحجم الملف في Supabase المجاني 50 ميجابايت.',
              style: TextStyle(color: AppColors.grey, fontSize: 12),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                        SizedBox(width: 10),
                        Text('جارٍ الرفع...'),
                      ],
                    )
                  : const Text('رفع وحفظ'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditBookSheet extends StatefulWidget {
  const _EditBookSheet({required this.book, required this.repo});
  final AdminBook book;
  final AdminRepository repo;

  @override
  State<_EditBookSheet> createState() => _EditBookSheetState();
}

class _EditBookSheetState extends State<_EditBookSheet> {
  late final TextEditingController _title;
  late bool _active;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.book.title);
    _active = widget.book.isActive;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'اكتب اسم الكتاب');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.repo
          .updateBook(widget.book.id, title: title, isActive: _active);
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'اسم الكتاب'),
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
    );
  }
}
