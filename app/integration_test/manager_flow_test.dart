// Drives the real app on Windows against a live PocketBase + engine, the
// way a manager uses it: sign in, build a week's plan, break a rule by hand
// and see it flagged, fix it, publish, then approve a request and send a new
// one. Run with the dev instance up:
//
//   flutter test integration_test/manager_flow_test.dart -d windows \
//     --dart-define=PB_URL=http://127.0.0.1:8190 \
//     --dart-define=ENGINE_URL=http://127.0.0.1:8191 \
//     --dart-define=DEMO_NOW=2026-07-24T14:00 \
//     --dart-define=LIVE_MANAGER=<email>:<password>
//
// It writes to that instance (a new plan week, a decision, a request).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shiftplanner/main.dart' as app;

const manager = String.fromEnvironment('LIVE_MANAGER');

Future<void> waitFor(WidgetTester t, Finder f, {int seconds = 40}) async {
  for (var i = 0; i < seconds * 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isNotEmpty) return;
  }
  final fields = t.widgetList<TextField>(find.byType(TextField)).map((w) => w.controller?.text).toList();
  final texts = t.widgetList<Text>(find.byType(Text)).map((w) => w.data).whereType<String>().take(80).join(' | ');
  final spin = find.byType(CircularProgressIndicator).evaluate().length;
  final types = <String>{};
  for (final e in find.byType(ConsumerStatefulWidget).evaluate()) {
    types.add(e.widget.runtimeType.toString());
  }
  for (final e in find.byType(ConsumerWidget).evaluate()) {
    types.add(e.widget.runtimeType.toString());
  }
  throw TestFailure('not found in ${seconds}s: $f\nspinners: $spin widgets: $types\nfields: $fields\ntexts: $texts');
}

Future<void> waitGone(WidgetTester t, Finder f, {int seconds = 30}) async {
  for (var i = 0; i < seconds * 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isEmpty) return;
  }
  throw TestFailure('still there after ${seconds}s: $f');
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text);
  await waitFor(t, f);
  await t.ensureVisible(f.last);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f.last, warnIfMissed: false);
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('manager: build, flag, fix, publish, approve, send', (t) async {
    final i = manager.indexOf(':');
    await app.main();
    await waitFor(t, find.text('Giriş yap'));
    await t.enterText(find.widgetWithText(TextField, 'E-posta'), manager.substring(0, i));
    await t.enterText(find.widgetWithText(TextField, 'Parola'), manager.substring(i + 1));
    await tapText(t, 'Giriş yap');

    // Move to the first week without a plan.
    await waitFor(t, find.byTooltip('Sonraki hafta'));
    for (var k = 0; k < 6 && find.text('Planı oluştur').evaluate().isEmpty; k++) {
      await t.tap(find.byTooltip('Sonraki hafta').first);
      await t.pump(const Duration(seconds: 1));
    }
    await tapText(t, 'Planı oluştur');
    await waitFor(t, find.textContaining('TASLAK'), seconds: 60);

    // A rest day turned into a morning shift breaks H3 and is flagged.
    final off = find.text('İzin');
    await waitFor(t, off);
    await t.ensureVisible(off.at(2));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(off.at(2), warnIfMissed: false);
    await waitFor(t, find.text('Uygula ve kontrol et'));
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Sabah')).first);
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'Uygula ve kontrol et');
    await waitFor(t, find.text('!'));

    await t.scrollUntilVisible(find.text('Ekibe yayınla'), -300, scrollable: find.byType(Scrollable).first);
    await tapText(t, 'Ekibe yayınla');
    await waitFor(t, find.textContaining('yayınlanamaz'));

    // Put the rest day back, then publish.
    final flagged = find.ancestor(of: find.text('!'), matching: find.byType(GestureDetector)).first;
    await t.ensureVisible(flagged);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(flagged, warnIfMissed: false);
    await waitFor(t, find.text('Uygula ve kontrol et'));
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('İzin')).first);
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'Uygula ve kontrol et');
    await waitGone(t, find.text('!'));
    await t.scrollUntilVisible(find.text('Ekibe yayınla'), -300, scrollable: find.byType(Scrollable).first);
    await tapText(t, 'Ekibe yayınla');
    await waitFor(t, find.text('Ekipte yayında'));

    // A forwarded absence: read, repaired, checked, then approved.
    await tapText(t, 'Talepler');
    await waitFor(t, find.text('Yeni talep'));
    await t.enterText(find.byType(TextField).first, 'Sinem: yarin gelemiyorum hastayim');
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'Gönder');
    await waitFor(t, find.text('Onayla, planı güncelle'), seconds: 90);
    await tapText(t, 'Onayla, planı güncelle');
    await waitFor(t, find.textContaining('Karar:'), seconds: 60);

    // A swap waits for the colleague before the manager can approve it.
    await t.enterText(find.byType(TextField).first, 'Buse: cumartesi Ece ile vardiyamizi degisebilir miyiz');
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'Gönder');
    await waitFor(t, find.text('Karşı tarafı bekliyor'), seconds: 90);  }, skip: manager.isEmpty);
}
