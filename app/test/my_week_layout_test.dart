import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftplanner/core/data/fake_backend.dart';
import 'package:shiftplanner/core/data/providers.dart';
import 'package:shiftplanner/core/util/lang.dart';
import 'package:shiftplanner/core/widgets/hasir.dart';
import 'package:shiftplanner/features/employee/presentation/my_week_page.dart';
import 'package:shiftplanner/features/schedule/presentation/plan_view.dart';
import 'package:shiftplanner/l10n/app_localizations.dart';

void main() {
  testWidgets('My Week cards align within each row on a wide screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1480, 1050);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final previousLanguage = AppLang.code;
    AppLang.code = 'en';
    addTearDown(() => AppLang.code = previousLanguage);

    final backend = FakeBackend();
    final view = await tester.runAsync(() async {
      for (final font in ['Fraunces', 'BricolageGrotesque', 'JetBrainsMono']) {
        final loader = FontLoader(font)
          ..addFont(rootBundle.load('assets/fonts/$font.ttf'));
        await loader.load();
      }
      await backend.signIn('ece@demo.test', 'test');
      final club = await backend.loadClub();
      final schedule = (await backend.schedules()).lastWhere(
        (s) => s.published,
      );
      return PlanView(
        club,
        schedule,
        schedule.weekStart.add(const Duration(days: 4)),
      );
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          backendProvider.overrideWithValue(backend),
          publishedViewProvider.overrideWith((ref) => view!),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(body: MyWeekPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Finder dayCard(String day) => find.ancestor(
      of: find.text(day),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).borderRadius ==
                BorderRadius.circular(24),
      ),
    );
    final monday = tester.getRect(dayCard('MONDAY'));
    for (final day in [
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ]) {
      final card = tester.getRect(dayCard(day));
      expect(card.top, monday.top);
      expect(card.bottom, monday.bottom);
    }

    Finder summaryCard(String title) =>
        find.ancestor(of: find.text(title), matching: find.byType(PaperCard));
    expect(
      tester.getRect(summaryCard('My hours')).bottom,
      tester.getRect(summaryCard('My requests')).bottom,
    );
  });
}
