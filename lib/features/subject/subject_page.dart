import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/widgets/soft_card.dart';
import '../../data/repositories/student_repository.dart';
import 'books_page.dart';
import 'review_units_page.dart';

/// تفاصيل المادة: قراءة الكتاب، المراجعة العامة، وموعد الامتحان الرسمي.
class SubjectPage extends StatelessWidget {
  const SubjectPage({
    super.key,
    required this.subject,
    required this.trackName,
  });

  final HomeSubject subject;
  final String trackName;

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل المادة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.greyLight,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      subject.isElective
                          ? Icons.star_outline_rounded
                          : Icons.menu_book_rounded,
                      size: 30,
                      color: AppColors.charcoal,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subject.nameAr,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${subject.isElective ? 'مادة اختيارية' : 'مادة أساسية'}'
                          ' · المساق $trackName',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: AppColors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'ماذا تريد أن تفعل؟',
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            _ActionCard(
              icon: Icons.picture_as_pdf_outlined,
              title: 'قراءة الكتاب',
              subtitle: 'الوصول إلى الكتاب بصيغة PDF',
              onTap: () => _open(context, BooksPage(subject: subject)),
            ),
            const SizedBox(height: 10),
            _ActionCard(
              icon: Icons.quiz_outlined,
              title: 'المراجعة العامة',
              subtitle: 'أسئلة المادة مقسمة حسب الوحدات',
              onTap: () => _open(context, ReviewUnitsPage(subject: subject)),
            ),
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'سيظهر تقدمك هنا',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'يظهر التقدم بعد بدء حل أسئلة المراجعة.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SoftCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.assignment_outlined,
                          color: AppColors.charcoal),
                      const SizedBox(width: 10),
                      Text(
                        'الامتحان الرسمي',
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'يقع امتحان هذه المادة في اليوم ${subject.examDay} من الجدول. '
                    'سيظهر موعده عند اعتماده، والامتحان الرسمي منفصل عن أسئلة المراجعة.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey, height: 1.7),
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

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: SoftCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 30, color: AppColors.charcoal),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: AppColors.grey),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: AppColors.grey),
          ],
        ),
      ),
    );
  }
}
