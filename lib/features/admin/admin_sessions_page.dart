import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/format.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_session_page.dart';
import 'admin_widgets.dart';

/// قائمة الدورات الامتحانية مع إنشاء دورة جديدة.
class AdminSessionsPage extends StatefulWidget {
  const AdminSessionsPage({super.key});

  @override
  State<AdminSessionsPage> createState() => _AdminSessionsPageState();
}

class _AdminSessionsPageState extends State<AdminSessionsPage> {
  final _repo = AdminRepository();
  late Future<List<AdminSession>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.sessions();
  }

  void _reload() => setState(() => _future = _repo.sessions());

  Future<void> _create() async {
    final draft = await showSessionForm(context);
    if (draft == null || !mounted) return;
    try {
      await _repo.createSession(
        title: draft.title,
        startsAt: draft.startsAt,
        endsAt: draft.endsAt,
        durationMinutes: draft.durationMinutes,
      );
      _reload();
    } catch (e) {
      showAdminError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الدورات الامتحانية')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: const Text('دورة جديدة'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<AdminSession>>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return StateView(
                icon: Icons.wifi_off_rounded,
                title: 'تعذر تحميل الدورات',
                message: arabicError(snap.error!),
                actionLabel: 'إعادة المحاولة',
                onAction: _reload,
              );
            }
            final list = snap.data!;
            if (list.isEmpty) {
              return const StateView(
                icon: Icons.event_note_outlined,
                title: 'لا توجد دورات بعد',
                message: 'أنشئ دورة ثم أضف إليها مواد المساقين.',
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
              children: [
                for (final s in list) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () async {
                      await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => AdminSessionPage(session: s),
                      ));
                      _reload();
                    },
                    child: SoftCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.title,
                                  style: theme.textTheme.titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${formatDateTimeAr(s.startsAt)}  ←  ${formatDateTimeAr(s.endsAt)}',
                                  style: theme.textTheme.bodySmall
                                      ?.copyWith(color: AppColors.grey),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_left,
                              color: AppColors.grey),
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

class SessionDraft {
  const SessionDraft(
      this.title, this.startsAt, this.endsAt, this.durationMinutes);
  final String title;
  final DateTime startsAt;
  final DateTime endsAt;
  final int durationMinutes;
}

/// نموذج إنشاء/تعديل الدورة. يُرجع null عند الإلغاء.
Future<SessionDraft?> showSessionForm(
  BuildContext context, {
  AdminSession? existing,
}) {
  return showModalBottomSheet<SessionDraft>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SessionForm(existing: existing),
  );
}

class _SessionForm extends StatefulWidget {
  const _SessionForm({this.existing});
  final AdminSession? existing;

  @override
  State<_SessionForm> createState() => _SessionFormState();
}

class _SessionFormState extends State<_SessionForm> {
  late final TextEditingController _title;
  late final TextEditingController _duration;
  late DateTime _start;
  late DateTime _end;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _duration =
        TextEditingController(text: '${e?.durationMinutes ?? 120}');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _start = e?.startsAt.toLocal() ?? today.add(const Duration(days: 7));
    _end = e?.endsAt.toLocal() ??
        today.add(const Duration(days: 13, hours: 23, minutes: 59));
  }

  @override
  void dispose() {
    _title.dispose();
    _duration.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final v = await pickDateTime(context, start ? _start : _end);
    if (v == null) return;
    setState(() => start ? _start = v : _end = v);
  }

  void _submit() {
    final title = _title.text.trim();
    final minutes = int.tryParse(_duration.text.trim());
    if (title.isEmpty) {
      setState(() => _error = 'اكتب اسم الدورة');
    } else if (minutes == null || minutes < 5 || minutes > 600) {
      setState(() => _error = 'مدة الجلسة بين 5 و600 دقيقة');
    } else if (!_end.isAfter(_start)) {
      setState(() => _error = 'نهاية الدورة يجب أن تكون بعد بدايتها');
    } else {
      Navigator.pop(context, SessionDraft(title, _start, _end, minutes));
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
              widget.existing == null ? 'دورة جديدة' : 'تعديل الدورة',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'اسم الدورة'),
            ),
            const SizedBox(height: 12),
            DateTimeField(
              label: 'بداية الدورة',
              value: formatDateTimeAr(_start.toUtc()),
              onTap: () => _pick(true),
            ),
            const SizedBox(height: 12),
            DateTimeField(
              label: 'نهاية الدورة',
              value: formatDateTimeAr(_end.toUtc()),
              onTap: () => _pick(false),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _duration,
              keyboardType: TextInputType.number,
              decoration:
                  const InputDecoration(labelText: 'مدة جلسة المادة بالدقائق'),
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
