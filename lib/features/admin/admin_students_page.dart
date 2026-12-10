import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/admin_repository.dart';
import 'admin_student_page.dart';
import 'admin_widgets.dart';

String statusLabel(String s) {
  switch (s) {
    case 'suspended':
      return 'موقوف';
    case 'deleted':
      return 'حذف مطلوب';
    default:
      return 'نشط';
  }
}

/// قائمة الطلاب: بحث وتصفية بالحالة.
class AdminStudentsPage extends StatefulWidget {
  const AdminStudentsPage({super.key});

  @override
  State<AdminStudentsPage> createState() => _AdminStudentsPageState();
}

class _AdminStudentsPageState extends State<AdminStudentsPage> {
  final _repo = AdminRepository();
  final _search = TextEditingController();
  final List<AdminStudent> _items = [];
  String? _status;
  bool _loading = true;
  bool _more = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _items.clear();
      });
    }
    try {
      final page = await _repo.students(
        search: _search.text,
        status: _status,
        offset: _items.length,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page);
        _more = page.length == 50;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Widget _chip(String label, String? value) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _status == value,
        onSelected: (_) {
          setState(() => _status = value);
          _load(reset: true);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الطلاب')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _load(reset: true),
                decoration: InputDecoration(
                  hintText: 'بحث بالاسم أو البريد',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _search.clear();
                      _load(reset: true);
                    },
                  ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _chip('الكل', null),
                  _chip('نشط', 'active'),
                  _chip('موقوف', 'suspended'),
                  _chip('حذف مطلوب', 'deleted'),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? StateView(
                          icon: Icons.wifi_off_rounded,
                          title: 'تعذر تحميل الطلاب',
                          message: arabicError(_error!),
                          actionLabel: 'إعادة المحاولة',
                          onAction: () => _load(reset: true),
                        )
                      : _items.isEmpty
                          ? const StateView(
                              icon: Icons.groups_outlined,
                              title: 'لا يوجد طلاب مطابقون',
                            )
                          : ListView(
                              padding:
                                  const EdgeInsets.fromLTRB(20, 12, 20, 24),
                              children: [
                                for (final s in _items) ...[
                                  InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: () async {
                                      await Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                        builder: (_) =>
                                            AdminStudentPage(student: s),
                                      ));
                                      _load(reset: true);
                                    },
                                    child: SoftCard(
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  s.displayName,
                                                  style: theme
                                                      .textTheme.titleSmall
                                                      ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700),
                                                ),
                                                if (s.email != null)
                                                  Text(
                                                    s.email!,
                                                    textDirection:
                                                        TextDirection.ltr,
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                            color: AppColors
                                                                .grey),
                                                  ),
                                                const SizedBox(height: 6),
                                                Wrap(spacing: 6, children: [
                                                  AdminTag(
                                                      statusLabel(s.status),
                                                      strong:
                                                          s.status != 'active'),
                                                  if (s.trackName != null)
                                                    AdminTag(s.trackName!),
                                                  if (s.average != null)
                                                    AdminTag(
                                                        '${s.average!.toStringAsFixed(1)}%'),
                                                ]),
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
                                if (_more)
                                  TextButton(
                                    onPressed: () => _load(),
                                    child: const Text('تحميل المزيد'),
                                  ),
                              ],
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
