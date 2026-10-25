import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/design.dart';
import '../data/repositories.dart';
import 'assistant/assistant_screen.dart';
import 'dashboard/dashboard_screen.dart';
import 'employee/employee_home.dart';
import 'plan/floor_screen.dart';
import 'plan/hours_screen.dart';
import 'plan/plan_screen.dart';
import 'reports/reports_screen.dart';
import 'requests/requests_screen.dart';
import 'settings/settings_screen.dart';

/// Adaptive shell: NavigationRail + header on wide screens (the desktop
/// "operations console"), bottom NavigationBar on phones.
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
    final wide = MediaQuery.sizeOf(context).width >= 950;

    final items = isManager
        ? const [
            (Icons.dashboard_outlined, Icons.dashboard, 'Genel Bakış'),
            (Icons.grid_view_outlined, Icons.grid_view, 'Plan'),
            (Icons.layers_outlined, Icons.layers, 'Katlar'),
            (Icons.timer_outlined, Icons.timer, 'Saatler'),
            (Icons.forum_outlined, Icons.forum, 'Talepler'),
            (Icons.smart_toy_outlined, Icons.smart_toy, 'Asistan'),
            (Icons.insights_outlined, Icons.insights, 'Raporlar'),
            (Icons.tune_outlined, Icons.tune, 'Ayarlar'),
          ]
        : const [
            (Icons.person_outline, Icons.person, 'Benim Haftam'),
            (Icons.forum_outlined, Icons.forum, 'Taleplerim'),
          ];

    final screens = isManager
        ? const [
            DashboardScreen(),
            PlanScreen(),
            FloorScreen(),
            HoursScreen(),
            RequestsScreen(),
            AssistantScreen(),
            ReportsScreen(),
            SettingsScreen(),
          ]
        : const [EmployeeHome(), RequestsScreen()];

    final body = Row(
      children: [
        if (wide) _Rail(items: items, selected: _tab, onSelect: (i) => setState(() => _tab = i)),
        if (wide) const VerticalDivider(width: 1),
        Expanded(
          child: Column(
            children: [
              _Header(title: items[_tab].$3),
              const Divider(height: 1),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, .015),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(key: ValueKey(_tab), child: screens[_tab]),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    Widget? bottomNav;
    if (!wide) {
      if (items.length <= 5) {
        bottomNav = NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            for (final it in items)
              NavigationDestination(
                  icon: Icon(it.$1), selectedIcon: Icon(it.$2), label: it.$3),
          ],
        );
      } else {
        // >5 destinations: first four + "Diğer" sheet (mobile managers)
        bottomNav = NavigationBar(
          selectedIndex: _tab < 4 ? _tab : 4,
          onDestinationSelected: (i) {
            if (i < 4) {
              setState(() => _tab = i);
              return;
            }
            showModalBottomSheet<void>(
              context: context,
              backgroundColor: Theme.of(context).cardColor,
              shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
              builder: (_) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var k = 4; k < items.length; k++)
                      ListTile(
                        leading: Icon(items[k].$1, color: _tab == k ? V.teal : null),
                        title: Text(items[k].$3),
                        trailing: _tab == k
                            ? const Icon(Icons.check_rounded, color: V.teal, size: 18)
                            : null,
                        onTap: () {
                          setState(() => _tab = k);
                          Navigator.pop(context);
                        },
                      ),
                  ],
                ),
              ),
            );
          },
          destinations: [
            for (final it in items.take(4))
              NavigationDestination(
                  icon: Icon(it.$1), selectedIcon: Icon(it.$2), label: it.$3),
            const NavigationDestination(
                icon: Icon(Icons.menu_rounded), label: 'Diğer'),
          ],
        );
      }
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: bottomNav,
    );
  }
}

class _Rail extends StatelessWidget {
  final List<(IconData, IconData, String)> items;
  final int selected;
  final ValueChanged<int> onSelect;

  const _Rail({required this.items, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return NavigationRail(
      selectedIndex: selected,
      onDestinationSelected: onSelect,
      labelType: NavigationRailLabelType.all,
      leading: Padding(
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
        child: Column(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: V.brandGradient,
                borderRadius: BorderRadius.circular(13),
                boxShadow: [BoxShadow(color: V.teal.withValues(alpha: .4), blurRadius: 14)],
              ),
              child: const CustomPaint(painter: _RailWave()),
            ),
            const SizedBox(height: 6),
            Text('VARDİYA',
                style: TextStyle(
                  fontSize: 9.5,
                  letterSpacing: 2.4,
                  fontWeight: FontWeight.w900,
                  color: Theme.of(context).colorScheme.onSurface,
                )),
          ],
        ),
      ),
      trailing: Expanded(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Consumer(builder: (context, ref, _) {
              final session = ref.watch(sessionProvider);
              final name = session?.business == null ? 'Demo' : 'Yönetici';
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InitialAvatar(name, size: 36),
                  const SizedBox(height: 4),
                  Text(name, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                  IconButton(
                    tooltip: 'Çıkış',
                    iconSize: 18,
                    onPressed: () => ref.read(sessionProvider.notifier).set(null),
                    icon: const Icon(Icons.logout),
                  ),
                ],
              );
            }),
          ),
        ),
      ),
      destinations: [
        for (final it in items)
          NavigationRailDestination(
            icon: Icon(it.$1),
            selectedIcon: Icon(it.$2),
            label: Text(it.$3),
          ),
      ],
    );
  }
}

class _RailWave extends CustomPainter {
  const _RailWave();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF06251F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 2; i++) {
      final path = Path();
      final y = size.height * (.42 + i * .24);
      path.moveTo(size.width * .18, y);
      path.cubicTo(size.width * .38, y - size.height * .18,
          size.width * .62, y + size.height * .18, size.width * .84, y);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Header extends StatelessWidget {
  final String title;
  const _Header({required this.title});

  @override
  Widget build(BuildContext context) {
    final showPills = MediaQuery.sizeOf(context).width >= 720;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      child: Row(
        children: [
          Text(title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 21)),
          const Spacer(),
          if (showPills) ...[
            const StatusPill('0 İHLAL', color: V.green, icon: Icons.verified_outlined),
            const SizedBox(width: 8),
            const StatusPill('YAYIMLANDI', color: V.teal, icon: Icons.public),
            const SizedBox(width: 10),
          ],
          const _Clock(),
        ],
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock();

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  DateTime _now = DateTime.now();
  Stream<DateTime>? _stream;
  // ignore: cancel_subscriptions
  Object? _sub;

  @override
  void initState() {
    super.initState();
    _stream = Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now());
    _sub = _stream!.listen((t) {
      if (mounted) setState(() => _now = t);
    });
  }

  @override
  void dispose() {
    (_sub as StreamSubscription<DateTime>?)?.cancel();
    _stream = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hh = _now.hour.toString().padLeft(2, '0');
    final mm = _now.minute.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: V.teal.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: V.teal.withValues(alpha: .3)),
      ),
      child: Row(
        children: [
          Icon(Icons.schedule, size: 13, color: V.teal),
          const SizedBox(width: 5),
          Text('$hh:$mm',
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 12.5, color: V.teal)),
        ],
      ),
    );
  }
}
