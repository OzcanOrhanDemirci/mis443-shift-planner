import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vardiya/data/models.dart';
import 'package:vardiya/data/repositories.dart';
import 'package:vardiya/features/auth/login_screen.dart';
import 'package:vardiya/features/plan/plan_screen.dart';
import 'package:vardiya/main.dart';

/// Bounded pumping: ambient animations (hero waves, tickers) make full
/// pumpAndSettle unreliable in tests, so we advance fixed frames instead.
Future<void> settle(WidgetTester tester, {int frames = 6}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('login shows brand, form and demo tour button', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: LoginScreen())));
    await settle(tester);
    expect(find.text('VARDİYA'), findsOneWidget);
    expect(find.byType(TextField), findsNWidgets(2));
    expect(find.textContaining('Demo modunda gez'), findsOneWidget);
    expect(find.text('Tekrar hoş geldin'), findsOneWidget);
  });

  testWidgets('demo button logs into the manager shell (wide: rail)', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [
      repositoryProvider.overrideWithValue(FakePlanRepository()),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const VardiyaApp(),
    ));
    await settle(tester);
    await tester.tap(find.textContaining('Demo modunda gez'));
    await settle(tester);

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Genel Bakış'), findsWidgets); // rail label + header title
    // dashboard KPIs render on the default tab
    expect(find.text('Haftalık maliyet'), findsOneWidget);
    expect(find.text('Yasal ihlal'), findsOneWidget);
  });

  testWidgets('plan grid: 25-person roster, day headers, shift cells, totals',
      (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [
      repositoryProvider.overrideWithValue(FakePlanRepository()),
    ]);
    container.read(sessionProvider.notifier).set(Session('t', 'manager', null));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const VardiyaApp(),
    ));
    await settle(tester);
    await tester.tap(find.text('Plan').first);
    await settle(tester);

    expect(find.text('Pzt'), findsOneWidget);
    expect(find.text('Paz'), findsOneWidget);
    expect(find.text('Ali'), findsWidgets);        // roster names render
    expect(find.text('Tolga'), findsWidgets);
    expect(find.text('Planı Oluştur (GA)'), findsOneWidget);
    expect(find.textContaining('/ 45 sa'), findsNothing); // totals column only
    expect(find.textContaining('45'), findsWidgets);      // hours totals visible
  });

  testWidgets('hours screen: bars, contract line, season rings', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [
      repositoryProvider.overrideWithValue(FakePlanRepository()),
    ]);
    container.read(sessionProvider.notifier).set(Session('t', 'manager', null));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const VardiyaApp(),
    ));
    await settle(tester);
    await tester.tap(find.text('Saatler').first);
    await settle(tester);

    expect(find.textContaining('HAFTALIK SAAT'), findsOneWidget); // SectionLabel uppercases
    expect(find.textContaining('sezon FM'), findsWidgets);
  });

  testWidgets('offline: readable hint instead of a crash', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final fake = FakePlanRepository()..failNext = true;
    await tester.pumpWidget(ProviderScope(
      overrides: [repositoryProvider.overrideWithValue(fake)],
      child: const MaterialApp(home: Scaffold(body: PlanScreen())),
    ));
    await settle(tester);
    expect(find.text('Sunucuya ulaşılamıyor'), findsOneWidget);
    expect(find.text('Son yayımlanmış plan salt okunur önbellekte.'), findsOneWidget);
  });

  testWidgets('narrow manager bar folds >5 destinations into Diğer',
      (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [
      repositoryProvider.overrideWithValue(FakePlanRepository()),
    ]);
    container.read(sessionProvider.notifier).set(Session('t', 'manager', null));
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const VardiyaApp(),
    ));
    await settle(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Diğer'), findsOneWidget);
    await tester.tap(find.text('Diğer'));
    await settle(tester);
    expect(find.text('Raporlar'), findsOneWidget);
    expect(find.text('Ayarlar'), findsOneWidget);
  });

  test('assignment parsing matches the engine schema', () {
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

  test('weekly plan grouping keeps day order', () {
    final plan = WeeklyPlan.fromJson(const {
      'week_start': '2026-07-13',
      'assignments': [
        {
          'employee_id': 'e16',
          'date': '2026-07-14',
          'shift': 'OFF',
          'position': null,
          'overtime_h': 0
        },
        {
          'employee_id': 'e16',
          'date': '2026-07-13',
          'shift': 'MORNING',
          'position': 'RUNNER',
          'overtime_h': 0
        },
      ],
    });
    final byEmp = plan.byEmployee();
    expect(byEmp['e16']!.first.shift, 'MORNING');
    expect(byEmp['e16']!.last.shift, 'OFF');
  });
}
