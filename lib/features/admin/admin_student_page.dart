import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/format.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_students_page.dart';
import 'admin_widgets.dart';

/// طالب واحد: بياناته ونتائج امتحاناته، وإيقاف/تفعيل أو حذف نهائي.
class AdminStudentPage extends StatefulWidget {
  const AdminStudentPage({super.key, required this.student});

  final AdminStudent student;

  @override
  State<AdminStudentPage> createState() => _AdminStudentPageState();
}

class _AdminStudentPageState extends State<AdminStudentPage> {
  final _repo = AdminRepository();
  late String _status;
  late Future<List<AdminStudentExam>> _future;
  bool _busy = false;

  AdminStudent get _s => widget.student;

  @override
  void initState() {
    super.initState();
    _status = _s.status;
    _future = _repo.studentExams(_s.id);
  }

  Future<void> _toggle() async {
    final suspend = _status == 'active';
    final ok = await confirmDialog(
      context,
      title: suspend ? 'إيقاف الحساب' : 'تفعيل الحساب',
      message: suspend
          ? 'سيُمنع ${_s.displayName} من الدخول إلى الامتحانات، ويُستثنى من الترتيب. متابعة؟'
          : 'سيعود ${_s.displayName} إلى الاستخدام والترتيب. متابعة؟',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final next = suspend ? 'suspended' : 'active';
      await _repo.setAccountStatus(_s.id, next);
      if (mounted) setState(() => _status = next);
    } catch (e) {
      showAdminError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _purge() async {
    final ok = await confirmDialog(
      context,
      title: 'حذف نهائي',
      message:
          'سيُحذف حساب ${_s.displayName} وكل بياناته ونتائجه نهائياً ولا يمكن التراجع. متابعة؟',
      confirmLabel: 'احذف نهائياً',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      await _repo.purgeAccount(_s.id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      showAdminError(context, e);
      if (mounted) setState(() => _busy = false);
    }
  }

  String _attemptLabel(AdminStudentExam e) {
    if (e.score != null) return '${e.score!.round()} / 100';
    switch (e.attemptStatus) {
      case 'in_progress':
        return 'قيد الإجراء';
      case 'submitted':
      case 'grading':
        return 'بانتظار التصحيح';
      case null:
      case 'not_started':
        return 'لم يبدأ';
      default:
        return e.attemptStatus!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_s.displayName, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            SoftCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    AdminTag(statusLabel(_status), strong: _status != 'active'),
                    if (_s.trackName != null) AdminTag(_s.trackName!),
                    if (_s.electiveName != null)
                      AdminTag('اختيارية: ${_s.electiveName}'),
                  ]),
                  const SizedBox(height: 12),
                  _line('الاسم الحقيقي', _s.realName ?? '-'),
                  _line('الاسم المستعار', _s.alias ?? '-'),
                  _line('البريد', _s.email ?? '-', ltr: true),
                  _line('تاريخ التسجيل', formatDateTimeAr(_s.createdAt)),
                  if (_s.completedSubjects != null)
                    _line('المواد المكتملة', '${_s.completedSubjects} من 7'),
                  if (_s.average != null)
                    _line('المتوسط النهائي',
                        '${_s.average!.toStringAsFixed(2)}%'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_status == 'deleted')
              FilledButton.icon(
                onPressed: _busy ? null : _purge,
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('حذف نهائي للحساب'),
              )
            else
              FilledButton.icon(
                onPressed: _busy ? null : _toggle,
                icon: Icon(_status == 'active'
                    ? Icons.block_rounded
                    : Icons.check_circle_outline),
                label: Text(
                    _status == 'active' ? 'إيقاف الحساب' : 'تفعيل الحساب'),
              ),
            const SizedBox(height: 20),
            Text('الامتحانات',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            FutureBuilder<List<AdminStudentExam>>(
              future: _future,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return Text(arabicError(snap.error!));
                }
                final list = snap.data!;
                if (list.isEmpty) {
                  return Text('لا توجد امتحانات لهذا الطالب بعد.',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: AppColors.grey));
                }
                return Column(
                  children: [
                    for (final e in list) ...[
                      SoftCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.subjectName,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                              fontWeight: FontWeight.w700)),
                                  Text('${e.sessionTitle} - اليوم ${e.examDay}',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: AppColors.grey)),
                                ],
                              ),
                            ),
                            AdminTag(_attemptLabel(e), strong: e.score != null),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value, {bool ltr = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(color: AppColors.grey, fontSize: 13)),
          ),
          Expanded(
            child: Text(value,
                textDirection: ltr ? TextDirection.ltr : null,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
