import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// نص إخلاء المسؤولية. يظهر في الصفحات التي فيها امتحان محاكٍ،
/// ويُستخدم نفسه في صفحة المساعدة ووصف المتجر.
const String kReviewDisclaimer =
    'مدرستي تطبيق مراجعات فقط. وضع الامتحان المحاكي للتدريب، '
    'ولا يمثّل امتحانات الشهادة السودانية الرسمية بأي صورة، '
    'ولا يصدر عنه أي اعتماد رسمي.';

/// شريط إخلاء المسؤولية بالأسود والرمادي.
class DisclaimerBanner extends StatelessWidget {
  const DisclaimerBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.greyLight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.grey.withAlpha(80)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.charcoal),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              kReviewDisclaimer,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.charcoal,
                    height: 1.6,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
