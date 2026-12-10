import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';
import '../../core/widgets/soft_card.dart';
import '../../core/widgets/user_avatar.dart';
import '../../data/repositories/student_repository.dart';

/// تعديل الملف الشخصي: الصورة والاسم المستعار.
/// الاسم الحقيقي والبريد للعرض فقط.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _repo = StudentRepository();
  final _alias = TextEditingController();

  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _alias.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final p = await _repo.fetchProfile();
      if (!mounted) return;
      setState(() {
        _profile = p;
        _alias.text = (p?['alias_name'] as String?) ?? '';
      });
    } catch (e) {
      if (mounted) setState(() => _error = arabicError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// يوم السماح التالي بتغيير الاسم المستعار، أو null إن كان متاحاً الآن.
  DateTime? get _nextAliasChange {
    final raw = _profile?['alias_changed_at'] as String?;
    if (raw == null) return null;
    final changed = DateTime.tryParse(raw);
    if (changed == null) return null;
    final next = changed.add(const Duration(days: 30));
    return next.isAfter(DateTime.now()) ? next.toLocal() : null;
  }

  Future<Uint8List> _shrink(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 512);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw Exception('image_decode_failed');
    return data.buffer.asUint8List();
  }

  Future<void> _pickAvatar() async {
    setState(() => _busy = true);
    try {
      final res = await FilePicker.platform.pickFiles(type: FileType.image);
      final path = res?.files.single.path;
      if (path == null) return;
      final raw = await File(path).readAsBytes();
      final png = await _shrink(raw);
      await _repo.uploadAvatar(
        png,
        oldPath: _profile?['avatar_path'] as String?,
      );
      await _load();
      _toast('تم تحديث الصورة');
    } catch (e) {
      if (mounted) _toast('تعذر تحديث الصورة، جرّب صورة أخرى');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _busy = true);
    try {
      await _repo.removeAvatar(oldPath: _profile?['avatar_path'] as String?);
      await _load();
      _toast('تمت إزالة الصورة');
    } catch (e) {
      if (mounted) _toast(arabicError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveAlias() async {
    final value = _alias.text.trim();
    if (value == (_profile?['alias_name'] as String?)) {
      _toast('لم يتغير الاسم المستعار');
      return;
    }
    setState(() => _busy = true);
    try {
      await _repo.changeAlias(value);
      await _load();
      _toast('تم تغيير الاسم المستعار');
    } catch (e) {
      if (mounted) _toast(arabicError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = _profile;
    final avatarPath = p?['avatar_path'] as String?;
    final next = _nextAliasChange;

    return Scaffold(
      appBar: AppBar(title: const Text('تعديل الملف الشخصي')),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _load,
                            child: const Text('إعادة المحاولة'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Center(
                        child: UserAvatar(
                          name: (p?['alias_name'] as String?) ?? '',
                          url: _repo.avatarUrlFor(avatarPath),
                          size: 104,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 44),
                            ),
                            onPressed: _busy ? null : _pickAvatar,
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: const Text('تغيير الصورة'),
                          ),
                          if (avatarPath != null && avatarPath.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            TextButton(
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 44),
                              ),
                              onPressed: _busy ? null : _removeAvatar,
                              child: const Text('إزالة'),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),
                      SoftCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ReadOnly(
                              label: 'الاسم الحقيقي',
                              value: p?['real_name'] as String?,
                              hint: 'لا يمكن تغيير الاسم الحقيقي من التطبيق',
                            ),
                            const SizedBox(height: 16),
                            _ReadOnly(label: 'البريد الإلكتروني', value: _repo.email),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SoftCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _alias,
                              enabled: next == null && !_busy,
                              maxLength: 30,
                              decoration: const InputDecoration(
                                labelText: 'الاسم المستعار',
                              ),
                            ),
                            Text(
                              next == null
                                  ? 'يمكن تغييره مرة كل 30 يوماً. يظهر للطلاب الآخرين في الترتيب.'
                                  : 'يمكنك تغييره مجدداً بعد ${next.day}/${next.month}/${next.year}',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.grey),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed:
                                  (next != null || _busy) ? null : _saveAlias,
                              child: _busy
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('حفظ الاسم المستعار'),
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

class _ReadOnly extends StatelessWidget {
  const _ReadOnly({required this.label, required this.value, this.hint});

  final String label;
  final String? value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey)),
        const SizedBox(height: 2),
        Text(
          (value == null || value!.isEmpty) ? '—' : value!,
          style: theme.textTheme.bodyLarge,
        ),
        if (hint != null)
          Text(hint!,
              style:
                  theme.textTheme.bodySmall?.copyWith(color: AppColors.grey)),
      ],
    );
  }
}
