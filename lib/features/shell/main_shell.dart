import 'package:flutter/material.dart';

import '../../core/widgets/state_views.dart';
import '../account/account_page.dart';
import '../home/home_page.dart';

/// الهيكل الرئيسي بعد الدخول: خمس تبويبات في شريط سفلي.
/// تبويبات الامتحانات والترتيب والشارات تُبنى في الخطوات التالية.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _pages = <Widget>[
    HomePage(),
    EmptyStateView(
      title: 'الامتحانات',
      message: 'تُبنى هذه الصفحة في خطوة لاحقة.',
    ),
    EmptyStateView(
      title: 'الترتيب',
      message: 'يظهر الترتيب بعد اكتمال امتحانات المواد السبع.',
    ),
    EmptyStateView(
      title: 'الشارات',
      message: 'تُبنى هذه الصفحة في خطوة لاحقة.',
    ),
    AccountPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: _pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment_rounded),
            label: 'الامتحانات',
          ),
          NavigationDestination(
            icon: Icon(Icons.leaderboard_outlined),
            selectedIcon: Icon(Icons.leaderboard_rounded),
            label: 'الترتيب',
          ),
          NavigationDestination(
            icon: Icon(Icons.workspace_premium_outlined),
            selectedIcon: Icon(Icons.workspace_premium_rounded),
            label: 'الشارات',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'الحساب',
          ),
        ],
      ),
    );
  }
}
