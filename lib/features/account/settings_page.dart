import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../data/repositories/student_repository.dart';

/// الإعدادات: اسم الطالب في الترتيب، الإشعارات، الصوت، وكلمة المرور.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _repo = StudentRepository();
  Map<String, dynamic>? _s;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final s = await _repo.fetchSettings();
      if (mounted) setState(() => _s = s);
    } catch (e) {
      if (mounted) setState(() => _error = arabicError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// يحدّث الشاشة فوراً ثم يحفظ، ويتراجع إن فشل الحفظ.
  Future<void> _change(String key, Object value) async {
    final old = _s?[key];
    setState(() => _s = {...?_s, key: value});
    try {
      await _repo.updateSettings({key: value});
    } catch (e) {
      if (!mounted) return;
      setState(() => _s = {...?_s, key: old});
      _toast(arabicError(e));
    }
  }

  Future<void> _changePassword() async {
    final pass = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تغيير كلمة المرور'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: pass,
            obscureText: true,
            decoration:
                const InputDecoration(labelText: 'كلمة المرور الجديدة'),
            validator: (v) => (v ?? '').length < 8
                ? 'كلمة المرور 8 أحرف على الأقل'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    final value = pass.text;
    pass.dispose();
    if (ok != true) return;
    try {
      await _repo.changePassword(value);
      if (mounted) _toast('تم تغيير كلمة المرور');
    } catch (e) {
      if (mounted) _toast(arabicError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _s;

    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null || s == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error ?? 'تعذر تحميل الإعدادات', textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: _load,
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    } else {
      final real = s['ranking_name_mode'] == 'real';
      body = ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('الترتيب',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('الاسم الذي يظهر للطلاب في الترتيب'),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('الاسم المستعار')),
                    ButtonSegment(value: true, label: Text('الاسم الحقيقي')),
                  ],
                  selected: {real},
                  onSelectionChanged: (v) =>
                      _change('ranking_name_mode', v.first ? 'real' : 'alias'),
                ),
                const SizedBox(height: 8),
                Text(
                  real
                      ? 'يظهر أول اسمين من اسمك الحقيقي فقط.'
                      : 'يظهر اسمك المستعار فقط.',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: AppColors.grey),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('التنبيهات',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('إشعارات الامتحانات'),
                  subtitle: const Text('تذكير بموعد امتحان المادة'),
                  value: s['exam_notifications'] == true,
                  onChanged: (v) => _change('exam_notifications', v),
                ),
                SwitchListTile(
                  title: const Text('إشعارات النتائج والترتيب'),
                  subtitle: const Text('عند نشر نتيجة أو تحديث الترتيب'),
                  value: s['result_notifications'] == true,
                  onChanged: (v) => _change('result_notifications', v),
                ),
                SwitchListTile(
                  title: const Text('الأصوات'),
                  subtitle: const Text('أصوات التنبيهات داخل التطبيق'),
                  value: s['sound_enabled'] == true,
                  onChanged: (v) => _change('sound_enabled', v),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 4),
            child: Text(
              'تُحفظ اختياراتك الآن، وتعمل الإشعارات عند تفعيلها في إصدار قادم.',
              style:
                  theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
            ),
          ),
          const SizedBox(height: 20),
          Text('الحساب',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.lock_outline_rounded),
              title: const Text('تغيير كلمة المرور'),
              trailing:
                  const Icon(Icons.chevron_left, color: AppColors.grey),
              onTap: _changePassword,
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: SafeArea(child: body),
    );
  }
}
