import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/format.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_exam_questions_page.dart';
import 'admin_sessions_page.dart';
import 'admin_stats_page.dart';
import 'admin_widgets.dart';

class _SessionBundle {
  const _SessionBundle(this.subjects, this.options);
  final List<AdminExamSubject> subjects;
  final List<AdminTrackSubject> options;
}

/// دورة واحدة: بياناتها ومواد المساقين فيها وجاهزية أسئلة كل مادة.
class AdminSessionPage extends StatefulWidget {
  const AdminSessionPage({super.key, required this.session});

  final AdminSession session;

  @override
  State<AdminSessionPage> createState() => _AdminSessionPageState();
}

class _AdminSessionPageState extends State<AdminSessionPage> {
  final _repo = AdminRepository();
  late AdminSession _session;
  late Future<_SessionBundle> _future;
  bool _deleted = false;

  @override
  void initState() {
    super.initState();
    _session = widget.session;
    _future = _load();
  }

  Future<_SessionBundle> _load() async {
    final subjects = await _repo.sessionSubjects(_session.id);
    final options = await _repo.trackSubjects();
    return _SessionBundle(subjects, options);
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _edit() async {
    final d = await showSessionForm(context, existing: _session);
    if (d == null || !mounted) return;
    try {
      await _repo.updateSession(
        _session.id,
        title: d.title,
        startsAt: d.startsAt,
        endsAt: d.endsAt,
        durationMinutes: d.durationMinutes,
      );
      if (!mounted) return;
      setState(() {
        _session = AdminSession(
          id: _session.id,
          title: d.title,
          startsAt: d.startsAt.toUtc(),
          endsAt: d.endsAt.toUtc(),
          durationMinutes: d.durationMinutes,
        );
      });
    } catch (e) {
      showAdminError(context, e);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(
      context,
      title: 'حذف الدورة',
      message: 'سيُحذف جدول الدورة وأسئلتها. لا يمكن التراجع. هل تريد المتابعة؟',
      confirmLabel: 'احذف',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteSession(_session.id);
      _deleted = true;
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  Future<void> _addSubject(_SessionBundle b) async {
    final used = {
      for (final s in b.subjects) '${s.trackId}|${s.subjectId}',
    };
    final available = b.options
        .where((o) => !used.contains('${o.trackId}|${o.subjectId}'))
        .toList();
    if (available.isEmpty) {
      showAdminInfo(context, 'كل مواد المساقين مضافة لهذه الدورة');
      return;
    }
    final d = await showSubjectForm(
      context,
      sessionStart: _session.startsAt.toLocal(),
      options: available,
    );
    if (d == null || !mounted) return;
    try {
      await _repo.addSessionSubject(
        sessionId: _session.id,
        trackId: d.trackId,
        subjectId: d.subjectId,
        day: d.day,
        opensAt: d.opensAt,
        closesAt: d.closesAt,
      );
      _reload();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  Future<void> _editSubject(AdminExamSubject s) async {
    final d = await showSubjectForm(
      context,
      sessionStart: _session.startsAt.toLocal(),
      options: const [],
      existing: s,
    );
    if (d == null || !mounted) return;
    try {
      await _repo.updateSessionSubject(
        s.id,
        day: d.day,
        opensAt: d.opensAt,
        closesAt: d.closesAt,
      );
      _reload();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  Future<void> _deleteSubject(AdminExamSubject s) async {
    if (s.attemptsCount > 0) {
      showAdminInfo(context, 'لا يمكن حذف مادة بدأ فيها طلاب');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'حذف المادة من الدورة',
      message: 'سيُحذف موعد ${s.subjectName} (${s.trackName}) وأسئلته. متابعة؟',
      confirmLabel: 'احذف',
    );
    if (!ok || !mounted) return;
    try {
      await _repo.deleteSessionSubject(s.id);
      _reload();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  Future<void> _openQuestions(AdminExamSubject s) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AdminExamQuestionsPage(subject: s),
    ));
    if (mounted && !_deleted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_session.title),
        actions: [
          IconButton(
            tooltip: 'المؤشرات',
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => AdminStatsPage(session: _session),
            )),
            icon: const Icon(Icons.bar_chart_rounded),
          ),
          IconButton(
            tooltip: 'تعديل الدورة',
            onPressed: _edit,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'حذف الدورة',
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      floatingActionButton: FutureBuilder<_SessionBundle>(
        future: _future,
        builder: (context, snap) => snap.hasData
            ? FloatingActionButton.extended(
                onPressed: () => _addSubject(snap.data!),
                icon: const Icon(Icons.add),
                label: const Text('إضافة مادة'),
              )
            : const SizedBox.shrink(),
      ),
      body: SafeArea(
        child: FutureBuilder<_SessionBundle>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل الدورة',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final subjects = snap.data!.subjects;
            final byTrack = <String, List<AdminExamSubject>>{};
            for (final s in subjects) {
              byTrack.putIfAbsent(s.trackName, () => []).add(s);
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'من ${formatDateTimeAr(_session.startsAt)}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      Text(
                        'إلى ${formatDateTimeAr(_session.endsAt)}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'مدة جلسة المادة: ${_session.durationMinutes} دقيقة',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.grey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (subjects.isEmpty)
                  const SizedBox(
                    height: 260,
                    child: StateView(
                      icon: Icons.playlist_add_rounded,
                      title: 'لم تُضف مواد بعد',
                      message: 'اضغط «إضافة مادة» لتحديد يوم كل امتحان وموعده.',
                    ),
                  ),
                for (final entry in byTrack.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 8),
                    child: Text(
                      entry.key,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  for (final s in entry.value) ...[
                    _SubjectTile(
                      subject: s,
                      onOpen: () => _openQuestions(s),
                      onEdit: () => _editSubject(s),
                      onDelete: () => _deleteSubject(s),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SubjectTile extends StatelessWidget {
  const _SubjectTile({
    required this.subject,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final AdminExamSubject subject;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = subject;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onOpen,
      child: SoftCard(
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.greyLight,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text('${s.examDay}',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.isElective ? '${s.subjectName} (اختيارية)' : s.subjectName,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatDateTimeAr(s.opensAt)}  ←  ${formatDateTimeAr(s.closesAt)}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      AdminTag('${s.questionCount} سؤالاً'),
                      AdminTag(
                        'المجموع ${s.marksTotal.toStringAsFixed(s.marksTotal == s.marksTotal.roundToDouble() ? 0 : 2)}',
                        strong: s.ready,
                      ),
                      if (!s.ready) const AdminTag('غير جاهز'),
                      if (s.attemptsCount > 0)
                        AdminTag('${s.attemptsCount} محاولة'),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'q') onOpen();
                if (v == 'e') onEdit();
                if (v == 'd') onDelete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'q', child: Text('الأسئلة')),
                PopupMenuItem(value: 'e', child: Text('تعديل الموعد')),
                PopupMenuItem(value: 'd', child: Text('حذف المادة')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class SubjectDraft {
  const SubjectDraft({
    required this.trackId,
    required this.subjectId,
    required this.day,
    required this.opensAt,
    required this.closesAt,
  });

  final String trackId;
  final String subjectId;
  final int day;
  final DateTime opensAt;
  final DateTime closesAt;
}

Future<SubjectDraft?> showSubjectForm(
  BuildContext context, {
  required DateTime sessionStart,
  required List<AdminTrackSubject> options,
  AdminExamSubject? existing,
}) {
  return showModalBottomSheet<SubjectDraft>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SubjectForm(
      sessionStart: sessionStart,
      options: options,
      existing: existing,
    ),
  );
}

class _SubjectForm extends StatefulWidget {
  const _SubjectForm({
    required this.sessionStart,
    required this.options,
    this.existing,
  });

  final DateTime sessionStart;
  final List<AdminTrackSubject> options;
  final AdminExamSubject? existing;

  @override
  State<_SubjectForm> createState() => _SubjectFormState();
}

class _SubjectFormState extends State<_SubjectForm> {
  AdminTrackSubject? _choice;
  late int _day;
  late DateTime _opens;
  late DateTime _closes;
  bool _touched = false;
  String? _error;

  bool get _elective =>
      widget.existing?.isElective ?? _choice?.isElective ?? false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _day = e.examDay;
      _opens = e.opensAt.toLocal();
      _closes = e.closesAt.toLocal();
      _touched = true;
    } else {
      _choice = widget.options.first;
      _day = _defaultDay(_choice!);
      _applyDefaults();
    }
  }

  int _defaultDay(AdminTrackSubject s) => s.isElective ? 7 : (s.examOrder ?? 1);

  void _applyDefaults() {
    final base = DateTime(widget.sessionStart.year, widget.sessionStart.month,
            widget.sessionStart.day)
        .add(Duration(days: _day - 1));
    _opens = base;
    _closes = base.add(const Duration(hours: 23, minutes: 59));
  }

  Future<void> _pick(bool opens) async {
    final v = await pickDateTime(context, opens ? _opens : _closes);
    if (v == null) return;
    setState(() {
      _touched = true;
      opens ? _opens = v : _closes = v;
    });
  }

  void _submit() {
    final choice = _choice;
    final e = widget.existing;
    if (e == null && choice == null) return;
    if (!_closes.isAfter(_opens)) {
      setState(() => _error = 'نهاية الامتحان يجب أن تكون بعد بدايته');
      return;
    }
    Navigator.pop(
      context,
      SubjectDraft(
        trackId: e?.trackId ?? choice!.trackId,
        subjectId: e?.subjectId ?? choice!.subjectId,
        day: _elective ? 7 : _day,
        opensAt: _opens,
        closesAt: _closes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.existing;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              e == null ? 'إضافة مادة للدورة' : 'تعديل موعد ${e.subjectName}',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            if (e == null)
              InputDecorator(
                decoration: const InputDecoration(labelText: 'المساق والمادة'),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<AdminTrackSubject>(
                    value: _choice,
                    isExpanded: true,
                    items: [
                      for (final o in widget.options)
                        DropdownMenuItem(
                          value: o,
                          child: Text(
                            '${o.trackName} - ${o.subjectName}${o.isElective ? ' (اختيارية)' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _choice = v;
                        _day = _defaultDay(v);
                        if (!_touched) _applyDefaults();
                      });
                    },
                  ),
                ),
              ),
            if (e == null) const SizedBox(height: 12),
            InputDecorator(
              decoration: InputDecoration(
                labelText: 'يوم الامتحان',
                helperText:
                    _elective ? 'المواد الاختيارية في اليوم السابع' : null,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _elective ? 7 : _day,
                  isExpanded: true,
                  items: [
                    for (var d = 1; d <= 7; d++)
                      DropdownMenuItem(value: d, child: Text('اليوم $d')),
                  ],
                  onChanged: _elective
                      ? null
                      : (v) {
                          if (v == null) return;
                          setState(() {
                            _day = v;
                            if (!_touched) _applyDefaults();
                          });
                        },
                ),
              ),
            ),
            const SizedBox(height: 12),
            DateTimeField(
              label: 'يفتح',
              value: formatDateTimeAr(_opens.toUtc()),
              onTap: () => _pick(true),
            ),
            const SizedBox(height: 12),
            DateTimeField(
              label: 'يُغلق',
              value: formatDateTimeAr(_closes.toUtc()),
              onTap: () => _pick(false),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(onPressed: _submit, child: const Text('حفظ')),
          ],
        ),
      ),
    );
  }
}
