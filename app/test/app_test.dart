import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya/data/models.dart';
import 'package:vardiya/data/repositories.dart';
import 'package:vardiya/features/auth/login_screen.dart';
import 'package:vardiya/features/plan/hours_screen.dart';
import 'package:vardiya/features/plan/plan_screen.dart';
import 'package:vardiya/features/shell.dart';

void main() {
  testWidgets('login screen renders email/password form', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.text('Giriş yap'), findsOneWidget);
    expect(find.text('Hesabım yok, kayıt ol'), findsOneWidget);
  });

  testWidgets('plan grid shows days and shift codes from the fake repo',
      (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: Scaffold(body: PlanScreen()))));
    await tester.pumpAndSettle();
    expect(find.text('Pzt'), findsOneWidget);
    expect(find.text('Paz'), findsOneWidget);
    expect(find.text('S'), findsWidgets); // morning cells
    expect(find.text('İzin'), findsWidgets); // Ali's OFF day
  });

  testWidgets('hours screen shows weekly totals against 45h', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: Scaffold(body: HoursScreen()))));
    await tester.pumpAndSettle();
    expect(find.textContaining('45 sa sözleşme'), findsWidgets);
    expect(find.textContaining('sa'), findsWidgets);
  });

  testWidgets('offline plan shows readable hint instead of crashing',
      (tester) async {
    final fake = FakePlanRepository()..failNext = true;
    await tester.pumpWidget(ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(fake)],
      child: const MaterialApp(home: Scaffold(body: PlanScreen())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Sunucuya ulaşılamıyor'), findsOneWidget);
  });

  testWidgets('session switches shell to manager destinations', (tester) async {
    final container = ProviderContainer(overrides: [
      repositoryProvider.overrideWithValue(FakePlanRepository()),
    ]);
    container.read(sessionProvider.notifier).set(Session('tok', 'manager', 'b1'));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: HomeShell()),
    ));
    await tester.pumpAndSettle();
    // manager's default tab shows the GA generate action
    expect(find.text('Planı oluştur (GA)'), findsOneWidget);
    // open the drawer to see the manager destinations
    final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).first);
    scaffold.openDrawer();
    await tester.pumpAndSettle();
    expect(find.text('Haftalık plan'), findsOneWidget);
    expect(find.text('Asistan'), findsOneWidget);
  });

  test('assignment parsing matches engine schema', () {
    final a = Assignment.fromJson(const {
      'employee_id': 'e16',
      'date': '2026-07-13',
      'shift': 'MORNING',
      'position': 'RUNNER',
      'overtime_h': 2,
    });
    expect(a.working, isTrue);
    expect(a.overtimeH, 2);
    expect(a.date, DateTime(2026, 7, 13));
  });

  test('weekly plan grid grouping', () {
    final plan = WeeklyPlan.fromJson(const {
      'week_start': '2026-07-13',
      'assignments': [
        {
          'employee_id': 'e16',
          'date': '2026-07-13',
          'shift': 'MORNING',
          'position': 'RUNNER',
          'overtime_h': 0
        },
        {
          'employee_id': 'e16',
          'date': '2026-07-14',
          'shift': 'OFF',
          'position': null,
          'overtime_h': 0
        },
      ],
    });
    final byEmp = plan.byEmployee();
    expect(byEmp['e16']!.length, 2);
    expect(byEmp['e16']![1].shift, 'OFF');
  });
}
