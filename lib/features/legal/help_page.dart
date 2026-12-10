import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../core/widgets/soft_card.dart';
import 'faq_page.dart';
import 'legal_content.dart';

/// مساعدة وتواصل: الأسئلة الشائعة وبريد الدعم.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('مساعدة وتواصل')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              'اختر الطريقة المناسبة للحصول على المساعدة.',
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.grey),
            ),
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const FaqPage()),
              ),
              child: SoftCard(
                child: Row(
                  children: [
                    const Icon(Icons.help_outline_rounded, size: 28),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('الأسئلة الشائعة',
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                          Text('اعثر على إجابة سريعة',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: AppColors.grey)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_left, color: AppColors.grey),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SoftCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.mail_outline_rounded, size: 28),
                      const SizedBox(width: 14),
                      Text('تواصل مع الدعم',
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'راسلنا واذكر نوع المشكلة ومسارك والجهاز المستخدم، ولا ترسل كلمة المرور أبداً.',
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: AppColors.charcoal, height: 1.7),
                  ),
                  const SizedBox(height: 10),
                  SelectableText(
                    supportEmail,
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                          const ClipboardData(text: supportEmail));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم نسخ البريد')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('نسخ البريد'),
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
