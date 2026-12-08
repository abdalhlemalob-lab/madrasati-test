import 'package:flutter/material.dart';

import '../features/auth/complete_profile_page.dart';
import '../features/auth/login_page.dart';
import '../features/shell/main_shell.dart';
import '../features/onboarding/elective_page.dart';
import '../features/onboarding/session_gate.dart';
import '../features/onboarding/track_choice_page.dart';

/// أسماء المسارات. الجذر '/' بوابة تحدد الشاشة حسب حالة الطالب.
class AppRoutes {
  AppRoutes._();

  static const home = '/';
  static const login = '/login';
  static const completeProfile = '/profile/complete';
  static const track = '/track';
  static const elective = '/elective';
  static const dashboard = '/dashboard';

  static Map<String, WidgetBuilder> get routes => {
        home: (_) => const SessionGate(),
        login: (_) => const LoginPage(),
        completeProfile: (_) => const CompleteProfilePage(),
        track: (_) => const TrackChoicePage(),
        elective: (_) => const ElectivePage(),
        dashboard: (_) => const MainShell(),
      };
}
