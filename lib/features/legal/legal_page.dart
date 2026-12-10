import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/widgets/soft_card.dart';
import 'legal_content.dart';

/// صفحة نصية بأقسام (سياسة الخصوصية، الشروط والأحكام).
class LegalPage extends StatelessWidget {
  const LegalPage({super.key, required this.title, required this.sections});

  final String title;
  final List<LegalSection> sections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              'آخر تحديث: $legalUpdated',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.grey),
            ),
            const SizedBox(height: 12),
            for (final s in sections) ...[
              SoftCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.heading,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    for (final p in s.paragraphs) _paragraph(context, p),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _paragraph(BuildContext context, String p) {
    final style = Theme.of(context)
        .textTheme
        .bodyMedium
        ?.copyWith(height: 1.8, color: AppColors.charcoal);
    final bullet = p.startsWith('- ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: bullet
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('•  ', style: style),
                Expanded(child: Text(p.substring(2), style: style)),
              ],
            )
          : Text(p, style: style),
    );
  }
}
