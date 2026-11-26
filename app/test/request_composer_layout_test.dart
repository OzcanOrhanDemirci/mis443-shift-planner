import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftplanner/core/data/fake_backend.dart';
import 'package:shiftplanner/core/data/providers.dart';
import 'package:shiftplanner/features/requests/presentation/requests_page.dart';
import 'package:shiftplanner/l10n/app_localizations.dart';

void main() {
  testWidgets('Paste and Send stay together when a sender is selected', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(340, 820);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final backend = FakeBackend();
    await tester.runAsync(() async {
      final font = FontLoader('Bricolage')
        ..addFont(rootBundle.load('assets/fonts/BricolageGrotesque.ttf'));
      await font.load();
      await backend.signIn('manager@demo.test', 'test');
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [backendProvider.overrideWithValue(backend)],
        child: const MaterialApp(
          locale: Locale('tr'),
          localizationsDelegates: L10n.localizationsDelegates,
          supportedLocales: L10n.supportedLocales,
          home: Scaffold(body: RequestsPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Gönderen kim?'));
    await tester.tap(find.text('Gönderen kim?'));
    await tester.pumpAndSettle();
    final menu = find.byType(PopupMenuItem<String>);
    final sender = find.descendant(of: menu, matching: find.text('Ramazan'));
    await tester.ensureVisible(sender);
    await tester.tap(sender);
    await tester.pumpAndSettle();

    final from = tester.getCenter(find.text('Gönderen: Ramazan'));
    final paste = tester.getCenter(find.text('Yapıştır'));
    final send = tester.getCenter(find.text('Gönder'));
    expect(from.dy, lessThan(paste.dy));
    expect(paste.dy, closeTo(send.dy, 1));
    expect(paste.dx, lessThan(send.dx));
  });
}
