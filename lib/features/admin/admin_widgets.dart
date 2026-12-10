import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/errors/error_messages.dart';

/// يختار تاريخاً ثم وقتاً، ويُرجع تاريخاً محلياً (أو null عند الإلغاء).
Future<DateTime?> pickDateTime(BuildContext context, DateTime initial) async {
  final d = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2024),
    lastDate: DateTime(2035),
  );
  if (d == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  if (t == null) return null;
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

void showAdminError(BuildContext context, Object e) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(arabicError(e))));
}

void showAdminInfo(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'تأكيد',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return ok == true;
}

/// شارة صغيرة للحالة.
class AdminTag extends StatelessWidget {
  const AdminTag(this.text, {super.key, this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: strong ? AppColors.black : AppColors.greyLight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: strong ? AppColors.white : AppColors.charcoal,
        ),
      ),
    );
  }
}

/// حقل اختيار وقت يعرض القيمة الحالية.
class DateTimeField extends StatelessWidget {
  const DateTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.edit_calendar_outlined),
        ),
        child: Text(value),
      ),
    );
  }
}

/// يفتح منتقي الملفات ويقرأ ملف JSON نصاً (null عند الإلغاء أو الفشل).
Future<String?> pickJsonText(BuildContext context) async {
  try {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    final path = res?.files.single.path;
    if (path == null) return null;
    final bytes = await File(path).readAsBytes();
    return utf8.decode(bytes, allowMalformed: false);
  } catch (_) {
    if (context.mounted) {
      showAdminInfo(context, 'تعذر قراءة الملف، تأكد أنه JSON بترميز UTF-8');
    }
    return null;
  }
}

/// زر «اختيار ملف JSON» الذي يملأ حقل النص بمحتوى الملف.
class PickJsonButton extends StatelessWidget {
  const PickJsonButton({super.key, required this.controller, this.onPicked});

  final TextEditingController controller;
  final VoidCallback? onPicked;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: () async {
        final text = await pickJsonText(context);
        if (text == null) return;
        controller.text = text;
        onPicked?.call();
      },
      icon: const Icon(Icons.attach_file_rounded),
      label: const Text('اختيار ملف JSON من الجهاز'),
    );
  }
}
