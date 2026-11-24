// Drives the real app in its wide layout against a live PocketBase + engine, start
// to finish in one pass: the manager builds a week with the engine, breaks a
// rule by hand and is refused at publish, puts it back, publishes, approves
// an absence (version 2) and forwards two swaps; the colleague accepts one
// and declines the other; the manager reads both answers and approves the
// accepted swap (version 3). Run with the dev instance up, on Windows or on
// an Android emulator set to a tablet size (`adb shell wm size 1600x2560`,
// `wm density 160`; the addresses are then http://10.0.2.2:...):
//
//   flutter test integration_test/manager_flow_test.dart -d windows \
//     --dart-define=PB_URL=http://127.0.0.1:8190 \
//     --dart-define=ENGINE_URL=http://127.0.0.1:8191 \
//     --dart-define=DEMO_NOW=2026-09-09T14:00 \
//     --dart-define=LIVE_MANAGER=<email>:<password> \
//     --dart-define=LIVE_EMPLOYEE=<email>:<password>
//
// The run owns one week, the week of DEMO_NOW, which the demo data leaves
// empty. It clears that week (plans, requests, overtime) before it starts
// and after it ends, so a run neither depends on what an earlier run left
// nor leaves anything behind. LIVE_EMPLOYEE must be Ece's account: the swap
// messages name her.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shiftplanner/main.dart' as app;

const pbUrl = String.fromEnvironment('PB_URL');
const manager = String.fromEnvironment('LIVE_MANAGER');
const employee = String.fromEnvironment('LIVE_EMPLOYEE');
const demoNow = String.fromEnvironment('DEMO_NOW');

(String, String) split(String s) {
  final i = s.indexOf(':');
  return (s.substring(0, i), s.substring(i + 1));
}

DateTime get testWeek {
  final now = DateTime.parse(demoNow);
  final d = DateTime.utc(now.year, now.month, now.day);
  return d.subtract(Duration(days: d.weekday - 1));
}

int isoWeekOf(DateTime monday) {
  final thursday = monday.add(const Duration(days: 3));
  final first = DateTime.utc(thursday.year, 1, 1);
  return 1 + thursday.difference(first).inDays ~/ 7;
}

String pbDate(DateTime d) => '${d.toIso8601String().substring(0, 10)} 00:00:00.000Z';

/// Removes what a run writes into its week. Returns how much it removed.
Future<int> clearTestWeek() async {
  final (email, pw) = split(manager);
  final pb = PocketBase(pbUrl);
  await pb.collection('users').authWithPassword(email, pw);
  final from = testWeek, to = testWeek.add(const Duration(days: 7));
  var n = 0;
  final plans = await pb.collection('schedules').getFullList(
        filter: 'week_start >= "${pbDate(from)}" && week_start < "${pbDate(to)}"',
      );
  for (final r in plans) {
    await pb.collection('schedules').delete(r.id);
    n++;
  }
  for (final r in await pb.collection('requests').getFullList()) {
    final parsed = r.data['parsed'];
    final dates = parsed is Map ? (parsed['resolved_dates'] as List? ?? const []) : const [];
    final inWeek = dates.any((d) {
      final t = DateTime.tryParse('${d}T00:00:00Z');
      return t != null && !t.isBefore(from) && t.isBefore(to);
    });
    if (inWeek) {
      await pb.collection('requests').delete(r.id);
      n++;
    }
  }
  final ot = await pb.collection('overtime_log').getFullList(
        filter: 'date >= "${pbDate(from)}" && date < "${pbDate(to)}"',
      );
  for (final r in ot) {
    await pb.collection('overtime_log').delete(r.id);
    n++;
  }
  return n;
}

String screenTexts(WidgetTester t) {
  final fields = t.widgetList<TextField>(find.byType(TextField)).map((w) => w.controller?.text).toList();
  final texts = t.widgetList<Text>(find.byType(Text)).map((w) => w.data).whereType<String>().take(120).join(' | ');
  return 'fields $fields · $texts';
}

Future<void> waitFor(WidgetTester t, Finder f, {int seconds = 40, String? what}) async {
  for (var i = 0; i < seconds * 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isNotEmpty) return;
  }
  throw TestFailure('${what ?? f} not on screen after ${seconds}s\non screen: ${screenTexts(t)}');
}

Future<void> waitGone(WidgetTester t, Finder f, {int seconds = 30}) async {
  for (var i = 0; i < seconds * 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
    if (f.evaluate().isEmpty) return;
  }
  throw TestFailure('still on screen after ${seconds}s: $f\non screen: ${screenTexts(t)}');
}

Future<void> tapOn(WidgetTester t, Finder f) async {
  await waitFor(t, f);
  await t.ensureVisible(f.last);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f.last, warnIfMissed: false);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> tapText(WidgetTester t, String text) => tapOn(t, find.text(text));

/// Opens the request with this message from the list. The demo data may
/// hold requests of the same people, so the names alone do not single one
/// out; where even the message is the same, the run's own is the newer one
/// and stands first.
Future<void> openRequest(WidgetTester t, String message) async {
  final f = find.text(message);
  await waitFor(t, f);
  await t.ensureVisible(f.first);
  await t.pump(const Duration(milliseconds: 300));
  await t.tap(f.first, warnIfMissed: false);
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> signIn(WidgetTester t, String account) async {
  final (email, pw) = split(account);
  await waitFor(t, find.widgetWithText(TextField, 'E-posta'));
  await t.enterText(find.widgetWithText(TextField, 'E-posta'), email);
  await t.enterText(find.widgetWithText(TextField, 'Parola'), pw);
  await t.pump(const Duration(milliseconds: 300));
  await tapText(t, 'Giriş yap');
}

Future<void> signOut(WidgetTester t) async {
  await tapOn(t, find.byKey(const ValueKey('account-menu')));
  await tapText(t, 'Çıkış yap');
  await waitFor(t, find.widgetWithText(TextField, 'E-posta'));
}

/// The plan page's kicker reads "HAFTA 37"; step until it shows [week].
Future<void> openWeek(WidgetTester t, int week) async {
  final kicker = find.textContaining(RegExp(r'^HAFTA \d+$'));
  await waitFor(t, kicker, what: 'the week kicker');
  for (var k = 0; k < 30; k++) {
    final shown = int.parse(t.widget<Text>(kicker.first).data!.substring(6));
    if (shown == week) return;
    await t.tap(find.byTooltip(shown < week ? 'Sonraki hafta' : 'Önceki hafta').first);
    await t.pump(const Duration(milliseconds: 600));
    await waitFor(t, kicker, what: 'the week kicker');
  }
  throw TestFailure('week $week not reached');
}

/// Types a message into the composer and sends it. The composer empties
/// itself when the request is saved and checked; that is the signal the
/// send is through (a failed send keeps the text and shows why).
Future<void> sendRequest(WidgetTester t, String message) async {
  await waitFor(t, find.text('Yeni talep'));
  final box = find.byType(TextField).first;
  // A second message into the same box: the test's keyboard connection of
  // the first one is gone though the test binding still counts the box as
  // focused, and the text would be dropped without a word. Start clean.
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pump(const Duration(milliseconds: 200));
  t.binding.focusedEditable = null;
  await t.enterText(box, message);
  await t.pump(const Duration(milliseconds: 300));
  expect(t.widget<TextField>(box).controller!.text, message, reason: 'the message did not reach the box');
  await tapText(t, 'Gönder');
  for (var i = 0; i < 120 * 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
    if (t.widget<TextField>(box).controller!.text.isEmpty) return;
  }
  throw TestFailure('"$message" was not accepted in 120s · on screen: ${screenTexts(t)}');
}

const oguzMsg = 'Oğuz: yarin gelemiyorum hastayim';
const tolgaMsg = 'Tolga: cumartesi Ece ile vardiyamizi degisebilir miyiz';
const kaanMsg = 'Kaan: pazar Ece ile vardiyamizi degisebilir miyiz';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final skip = manager.isEmpty || employee.isEmpty || demoNow.isEmpty || pbUrl.isEmpty;

  testWidgets('one pass: build, refuse, publish, absence, swaps answered', (t) async {
    await clearTestWeek();
    addTearDown(clearTestWeek);

    // A session kept from an earlier run would skip the sign-in screen, and
    // a kept English choice would show other texts than the Turkish ones
    // this run looks for.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pb_auth');
    await prefs.remove('locale');
    await app.main();
    await signIn(t, manager);

    // The run's own week is empty: build it with the engine.
    await openWeek(t, isoWeekOf(testWeek));
    await tapText(t, 'Planı oluştur');
    await waitFor(t, find.textContaining('TASLAK'), seconds: 90, what: 'the draft badge');

    // A rest day turned into a morning shift breaks a rule: flagged, and
    // publishing is refused.
    final off = find.text('İzin');
    await waitFor(t, off);
    await t.ensureVisible(off.at(2));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(off.at(2), warnIfMissed: false);
    await waitFor(t, find.text('Uygula ve kontrol et'));
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('Sabah')).first);
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'Uygula ve kontrol et');
    await waitFor(t, find.text('!'), what: 'the flag on the edited cell');
    await tapText(t, 'Ekibe yayınla');
    await waitFor(t, find.textContaining('yayınlanamaz'), what: 'the refusal message');
    expect(find.textContaining('TASLAK'), findsWidgets);

    // Put the rest day back, then publish.
    await tapOn(t, find.ancestor(of: find.text('!'), matching: find.byType(GestureDetector)).first);
    await waitFor(t, find.text('Uygula ve kontrol et'));
    await t.tap(find.descendant(of: find.byType(Dialog), matching: find.text('İzin günü')).first);
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'Uygula ve kontrol et');
    await waitGone(t, find.text('!'));
    await tapText(t, 'Ekibe yayınla');
    await waitFor(t, find.text('Ekipte yayında'));
    await waitFor(t, find.textContaining('YAYINDA · V1'), what: 'published version 1');

    // A forwarded absence: read, repaired, checked, approved -> version 2.
    await tapText(t, 'Talepler');
    await sendRequest(t, oguzMsg);
    await openRequest(t, oguzMsg);
    await tapText(t, 'Onayla, planı güncelle');
    await waitFor(t, find.textContaining('Karar:'), seconds: 60, what: 'the decision line');
    await tapText(t, 'Haftalık plan');
    await waitFor(t, find.textContaining('YAYINDA · V2'), what: 'published version 2');

    // Two swaps with Ece: each waits for her before the manager can approve.
    await tapText(t, 'Talepler');
    await sendRequest(t, tolgaMsg);
    await openRequest(t, tolgaMsg);
    await waitFor(t, find.text('Karşı tarafı bekliyor'));
    await sendRequest(t, kaanMsg);
    await openRequest(t, kaanMsg);
    await waitFor(t, find.text('Karşı tarafı bekliyor'));

    // Ece accepts the first and declines the second.
    await tapText(t, 'Haftalık plan');
    await signOut(t);
    await signIn(t, employee);
    await waitFor(t, find.textContaining('seninle vardiya değişmek istiyor'), what: 'the swap notice on her week');
    await tapText(t, 'Talepler');
    await openRequest(t, tolgaMsg);
    await tapText(t, 'Takası kabul et');
    await waitFor(t, find.textContaining('KABUL ETTİN'), what: 'her acceptance on the request');
    await openRequest(t, kaanMsg);
    await tapText(t, 'Reddet');
    await waitFor(t, find.textContaining('KABUL ETMEDİN'), what: 'her refusal on the request');
    await tapText(t, 'Haftam');
    await signOut(t);

    // The manager reads both answers: the accepted swap can now be decided,
    // the declined one cannot.
    await signIn(t, manager);
    await tapText(t, 'Talepler');
    await openRequest(t, kaanMsg);
    await waitFor(t, find.textContaining('KARŞI TARAF KABUL ETMEDİ'), what: 'the refusal, as the manager sees it');
    expect(find.text('Onayla, planı güncelle'), findsNothing);
    await openRequest(t, tolgaMsg);
    await waitFor(t, find.textContaining('KARŞI TARAF KABUL ETTİ'), what: 'the acceptance, as the manager sees it');
    await tapText(t, 'Onayla, planı güncelle');
    await waitFor(t, find.textContaining('Karar:'), seconds: 60, what: 'the decision line on the swap');
    await tapText(t, 'Haftalık plan');
    await waitFor(t, find.textContaining('YAYINDA · V3'), what: 'published version 3');
  }, skip: skip);
}
