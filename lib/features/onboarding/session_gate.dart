import 'package:flutter/material.dart';

import '../../core/errors/error_messages.dart';
import '../../data/repositories/student_repository.dart';
import '../auth/complete_profile_page.dart';
import '../admin/admin_home_page.dart';
import '../auth/login_page.dart';
import '../shell/main_shell.dart';
import 'account_blocked_page.dart';
import 'elective_page.dart';
import 'track_choice_page.dart';

/// البوابة: تعرض الشاشة المناسبة لحالة الطالب الحالية.
class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  final _repo = StudentRepository();
  late Future<StartStep> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.resolveStartStep();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StartStep>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(arabicError(snap.error!),
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(
                          () => _future = _repo.resolveStartStep()),
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        switch (snap.data!) {
          case StartStep.login:
            return const LoginPage();
          case StartStep.completeProfile:
            return const CompleteProfilePage();
          case StartStep.track:
            return const TrackChoicePage();
          case StartStep.elective:
            return const ElectivePage();
          case StartStep.home:
            return const MainShell();
          case StartStep.admin:
            return const AdminHomePage(standalone: true);
          case StartStep.suspended:
            return const AccountBlockedPage(deleted: false);
          case StartStep.deleted:
            return const AccountBlockedPage(deleted: true);
        }
      },
    );
  }
}
