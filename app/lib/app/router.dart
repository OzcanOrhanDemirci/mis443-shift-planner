import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config.dart';
import '../core/data/providers.dart';
import '../core/widgets/hasir.dart';
import '../features/auth/presentation/sign_in_page.dart';
import '../features/employee/presentation/my_week_page.dart';
import '../features/floors/presentation/who_where_page.dart';
import '../features/hours/presentation/team_hours_page.dart';
import '../features/reports/presentation/reports_page.dart';
import '../features/requests/presentation/requests_page.dart';
import '../features/requests/presentation/share_intake.dart';
import '../features/schedule/presentation/weekly_plan_page.dart';
import '../features/settings/presentation/settings_page.dart';
import 'shell.dart';

/// Rebuilds the router's redirect when the session changes.
class _AuthListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final listen = _AuthListenable();
  ref.listen(authProvider, (_, _) => listen.ping());
  ref.onDispose(listen.dispose);

  // Keyed by the path alone: a query change (the selected request) updates
  // the page in place instead of replacing it and its half-typed text.
  Page<void> fade(GoRouterState s, Widget child) => CustomTransitionPage<void>(
        key: ValueKey(s.matchedLocation),
        child: child,
        transitionDuration: const Duration(milliseconds: 180),
        // The pages are see-through (the shell paints the plaster ground),
        // so the page coming in carries its own ground while it fades in;
        // otherwise the page going out showed through its gaps and then
        // vanished at once when the switch ended.
        transitionsBuilder: (context, a, _, c) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: PlasterBackground(tile: isWide(context) ? 820 : 520, child: c),
        ),
      );

  return GoRouter(
    initialLocation: AppConfig.demoRoute.isNotEmpty
        ? AppConfig.demoRoute
        : (ref.read(authProvider)?.isManager ?? true)
            ? '/plan'
            : '/haftam',
    refreshListenable: listen,
    redirect: (context, state) {
      final s = ref.read(authProvider);
      final atLogin = state.matchedLocation == '/giris';
      if (s == null) return atLogin ? null : '/giris';
      if (atLogin) {
        if (ref.read(sharedTextProvider) != null) return '/talepler';
        return s.isManager ? '/plan' : '/haftam';
      }
      final managerOnly = ['/ekip', '/raporlar', '/ayarlar'];
      if (!s.isManager && managerOnly.any(state.matchedLocation.startsWith)) return '/haftam';
      if (s.isManager && state.matchedLocation.startsWith('/haftam')) return '/plan';
      return null;
    },
    routes: [
      GoRoute(path: '/giris', pageBuilder: (_, s) => fade(s, const SignInPage())),
      ShellRoute(
        builder: (context, state, child) => AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/plan', pageBuilder: (_, s) => fade(s, const WeeklyPlanPage())),
          GoRoute(path: '/kim-nerede', pageBuilder: (_, s) => fade(s, const WhoWherePage())),
          GoRoute(
            path: '/talepler',
            pageBuilder: (_, s) => fade(s, RequestsPage(selectedId: s.uri.queryParameters['id'])),
          ),
          GoRoute(path: '/ekip', pageBuilder: (_, s) => fade(s, const TeamHoursPage())),
          GoRoute(path: '/raporlar', pageBuilder: (_, s) => fade(s, const ReportsPage())),
          GoRoute(path: '/ayarlar', pageBuilder: (_, s) => fade(s, const SettingsPage())),
          GoRoute(path: '/haftam', pageBuilder: (_, s) => fade(s, const MyWeekPage())),
        ],
      ),
    ],
  );
});
