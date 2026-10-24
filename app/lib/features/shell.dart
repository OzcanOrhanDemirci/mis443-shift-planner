import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories.dart';
import 'assistant/assistant_screen.dart';
import 'employee/employee_home.dart';
import 'plan/floor_screen.dart';
import 'plan/hours_screen.dart';
import 'plan/plan_screen.dart';
import 'reports/reports_screen.dart';
import 'requests/requests_screen.dart';
import 'settings/settings_screen.dart';

/// Navigation shell: managers see everything; employees see their own view.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final isManager = session?.isManager ?? false;
    final destinations = isManager
        ? const [
            NavigationDrawerDestination(
                icon: Icon(Icons.grid_on), label: Text('Haftalık plan')),
            NavigationDrawerDestination(
                icon: Icon(Icons.layers), label: Text('Kim nerede')),
            NavigationDrawerDestination(
                icon: Icon(Icons.timer), label: Text('Saatler')),
            NavigationDrawerDestination(
                icon: Icon(Icons.chat_bubble_outline), label: Text('Talepler')),
            NavigationDrawerDestination(
                icon: Icon(Icons.smart_toy_outlined), label: Text('Asistan')),
            NavigationDrawerDestination(
                icon: Icon(Icons.bar_chart), label: Text('Raporlar')),
            NavigationDrawerDestination(
                icon: Icon(Icons.settings), label: Text('Ayarlar')),
          ]
        : const [
            NavigationDrawerDestination(
                icon: Icon(Icons.person), label: Text('Benim haftam')),
            NavigationDrawerDestination(
                icon: Icon(Icons.chat_bubble_outline), label: Text('Taleplerim')),
          ];
    final screens = isManager
        ? const [
            PlanScreen(),
            FloorScreen(),
            HoursScreen(),
            RequestsScreen(),
            AssistantScreen(),
            ReportsScreen(),
            SettingsScreen(),
          ]
        : const [EmployeeHome(), RequestsScreen()];

    return Scaffold(
      appBar: AppBar(title: const Text('Vardiya'), actions: [
        if (session != null)
          IconButton(
            tooltip: 'Çıkış',
            icon: const Icon(Icons.logout),
            onPressed: () =>
                ref.read(sessionProvider.notifier).set(null),
          ),
      ]),
      drawer: NavigationDrawer(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          setState(() => _tab = i);
          Navigator.pop(context);
        },
        children: destinations,
      ),
      body: screens[_tab],
    );
  }
}
