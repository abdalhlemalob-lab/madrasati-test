import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/widgets/state_views.dart';
import '../../data/repositories/student_repository.dart';

/// تظهر لحساب موقوف أو محذوف بدل التطبيق.
class AccountBlockedPage extends StatelessWidget {
  const AccountBlockedPage({super.key, required this.deleted});

  final bool deleted;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StateView(
                icon: Icons.block_rounded,
                title: deleted ? 'تم طلب حذف هذا الحساب' : 'حسابك موقوف',
                message: deleted
                    ? 'سيُحذف الحساب نهائياً من قبل الإدارة.'
                    : 'تواصل مع الإدارة لمعرفة السبب وإعادة تفعيل حسابك.',
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    final nav = Navigator.of(context);
                    await StudentRepository().signOut();
                    nav.pushNamedAndRemoveUntil(AppRoutes.home, (_) => false);
                  },
                  child: const Text('تسجيل الخروج'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
