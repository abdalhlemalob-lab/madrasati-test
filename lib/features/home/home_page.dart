import 'package:flutter/material.dart';

import '../../core/widgets/disclaimer_banner.dart';
import '../../core/widgets/state_views.dart';

/// صفحة مؤقتة. تُبنى الرئيسية الحقيقية في الخطوة 3 بعد التسجيل واختيار المساق.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('مدرستي')),
      body: const Column(
        children: [
          DisclaimerBanner(),
          Expanded(
            child: EmptyStateView(
              title: 'الصفحة الرئيسية',
              message: 'ستُبنى في الخطوة 3 بعد اكتمال التسجيل واختيار المساق.',
            ),
          ),
        ],
      ),
    );
  }
}
