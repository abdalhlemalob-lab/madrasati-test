import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/widgets/soft_card.dart';
import 'legal_content.dart';

/// الأسئلة الشائعة مع بحث.
class FaqPage extends StatefulWidget {
  const FaqPage({super.key});

  @override
  State<FaqPage> createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = faqItems
        .where((f) =>
            _q.isEmpty || f.question.contains(_q) || f.answer.contains(_q))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('الأسئلة الشائعة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            TextField(
              onChanged: (v) => setState(() => _q = v.trim()),
              decoration: const InputDecoration(
                hintText: 'ابحث في الأسئلة',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text('لا توجد نتائج مطابقة',
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: AppColors.grey)),
                ),
              ),
            for (final f in items) ...[
              SoftCard(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Theme(
                  data: theme.copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    title: Text(f.question,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    childrenPadding:
                        const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(f.answer,
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(height: 1.8, color: AppColors.charcoal)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}
