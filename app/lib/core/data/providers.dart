import 'dart:async';

import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/club/domain/club.dart';
import '../../features/requests/domain/request.dart';
import '../../features/schedule/domain/plan.dart';
import '../config.dart';
import '../util/lang.dart';
import 'backend.dart';
import 'fake_backend.dart';
import 'pb_backend.dart';

part 'providers.g.dart';

/// The device's preferences, read once at start (main.dart); null in tests
/// that build the app without them.
@Riverpod(keepAlive: true)
SharedPreferences? devicePrefs(Ref ref) => null;

@Riverpod(keepAlive: true)
Backend backend(Ref ref) => AppConfig.useFake
    ? FakeBackend()
    : PbBackend(AppConfig.pbUrl, AppConfig.engineUrl, prefs: ref.watch(devicePrefsProvider));

@Riverpod(keepAlive: true)
class Auth extends _$Auth {
  @override
  Session? build() {
    final b = ref.watch(backendProvider);
    final sub = b.sessionChanges.listen((s) => state = s);
    ref.onDispose(sub.cancel);
    return b.session;
  }

  Future<void> signIn(String email, String password) =>
      ref.read(backendProvider).signIn(email.trim(), password);

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required String businessName,
    required bool withSample,
  }) =>
      ref.read(backendProvider).signUpManager(
            name: name.trim(),
            email: email.trim(),
            password: password,
            businessName: businessName.trim(),
            withSample: withSample,
          );

  Future<void> signOut() => ref.read(backendProvider).signOut();
}

/// "Now" for the live views. A DEMO_NOW define pins it; the sample club
/// without servers pins it to a peak-season Friday afternoon.
@Riverpod(keepAlive: true)
class Clock extends _$Clock {
  @override
  DateTime build() {
    final pinned = DateTime.tryParse(AppConfig.demoNow);
    if (pinned != null) return pinned;
    if (ref.watch(backendProvider).isFake) return DateTime(2026, 7, 24, 14);
    final t = Timer.periodic(const Duration(minutes: 1), (_) => state = DateTime.now());
    ref.onDispose(t.cancel);
    return DateTime.now();
  }
}

/// Bumps whenever the backend reports a record change (realtime).
@Riverpod(keepAlive: true)
Stream<String> recordChanges(Ref ref) => ref.watch(backendProvider).changes;

@Riverpod(keepAlive: true)
Future<Club> club(Ref ref) async {
  final s = ref.watch(authProvider);
  if (s == null) throw BackendError(AppLang.l10n.errNoSession);
  final b = ref.watch(backendProvider);
  final sub = b.changes.where((c) => c == 'employees').listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
  return b.loadClub();
}

@Riverpod(keepAlive: true)
class Schedules extends _$Schedules {
  @override
  Future<List<Schedule>> build() async {
    final s = ref.watch(authProvider);
    if (s == null) return const [];
    final b = ref.watch(backendProvider);
    final sub = b.changes.where((c) => c == 'schedules').listen((_) => ref.invalidateSelf());
    ref.onDispose(sub.cancel);
    final list = await b.schedules();
    list.sort((a, b) {
      final w = a.weekStart.compareTo(b.weekStart);
      return w != 0 ? w : a.version.compareTo(b.version);
    });
    return list;
  }
}

@Riverpod(keepAlive: true)
class Requests extends _$Requests {
  @override
  Future<List<ShiftRequest>> build() async {
    final s = ref.watch(authProvider);
    if (s == null) return const [];
    final b = ref.watch(backendProvider);
    final sub = b.changes.where((c) => c == 'requests').listen((_) => ref.invalidateSelf());
    ref.onDispose(sub.cancel);
    final list = await b.requests();
    list.sort((a, b) => b.created.compareTo(a.created));
    return list;
  }
}

@Riverpod(keepAlive: true)
Future<List<OvertimeEntry>> overtimeLog(Ref ref) async {
  final s = ref.watch(authProvider);
  if (s == null) return const [];
  return ref.watch(backendProvider).overtimeLog();
}

/// The plan week on screen; null means "the week of the latest schedule".
@Riverpod(keepAlive: true)
class SelectedWeek extends _$SelectedWeek {
  @override
  DateTime? build() => null;
  void set(DateTime? w) => state = w;
}

/// Weeks that have at least one schedule, oldest first.
@riverpod
List<DateTime> planWeeks(Ref ref) {
  final list = ref.watch(schedulesProvider).value ?? const [];
  final weeks = <DateTime>{for (final s in list) s.weekStart}.toList()..sort();
  return weeks;
}

/// The week on screen: the selected one, else the one containing today,
/// else the latest planned week.
@riverpod
DateTime? activeWeek(Ref ref) {
  final sel = ref.watch(selectedWeekProvider);
  if (sel != null) return sel;
  final weeks = ref.watch(planWeeksProvider);
  final today = mondayOf(ref.watch(clockProvider));
  if (weeks.isEmpty) return today;
  return weeks.contains(today) ? today : weeks.last;
}

/// The latest version of the active week (drafts only for the manager;
/// the backend already hides drafts from employees).
@riverpod
Schedule? currentSchedule(Ref ref) {
  final week = ref.watch(activeWeekProvider);
  final list = ref.watch(schedulesProvider).value ?? const [];
  final ofWeek = [for (final s in list) if (s.weekStart == week) s];
  if (ofWeek.isEmpty) return null;
  ofWeek.sort((a, b) => a.version.compareTo(b.version));
  return ofWeek.last;
}

/// The published version of the active week, if any.
@riverpod
Schedule? publishedSchedule(Ref ref) {
  final week = ref.watch(activeWeekProvider);
  final list = ref.watch(schedulesProvider).value ?? const [];
  final pub = [for (final s in list) if (s.weekStart == week && s.published) s];
  if (pub.isEmpty) return null;
  pub.sort((a, b) => a.version.compareTo(b.version));
  return pub.last;
}

/// Tuesday through Sunday of the latest available previous week.
Map<String, List<int>>? previousWeekTail(List<Schedule> schedules, DateTime week) {
  final start = week.subtract(const Duration(days: 7));
  Schedule? previous;
  for (final schedule in schedules) {
    if (schedule.weekStart == start && (previous == null || schedule.version > previous.version)) {
      previous = schedule;
    }
  }
  if (previous == null) return null;
  const codes = {Shift.off: 0, Shift.morning: 1, Shift.evening: 2, Shift.night: 3, Shift.leave: 4};
  return {
    for (final e in previous.plan.cells.entries) e.key: [for (final a in e.value.skip(1)) codes[a.shift]!],
  };
}

/// Ask once per schedule revision, including in-place edits to a draft.
@Riverpod(keepAlive: true)
Future<Map<String, FatigueReading>> planFatigue(Ref ref, String id, int version, DateTime? updated) async {
  final backend = ref.watch(backendProvider);
  if (backend.isFake || ref.watch(authProvider) == null) return const {};
  final schedules = ref.read(schedulesProvider).value ?? const <Schedule>[];
  final schedule = schedules.where((s) => s.id == id && s.version == version && s.updated == updated).firstOrNull;
  if (schedule == null) return const {};
  final week = WeekContext(
    weekStart: schedule.weekStart,
    prevTail: previousWeekTail(schedules, schedule.weekStart),
  );
  try {
    return {for (final row in await backend.fatigue(week, schedule.plan)) row.employeeId: row};
  } catch (_) {
    // This optional reading must never interrupt the hours screen.
    return const {};
  }
}

/// Approved absences that are the person's own sick leave, as
/// "employee id|yyyy-mm-dd". The plan stores every approved absence as the
/// same leave cell; why it was given is on the request. Only these cells
/// read "Rapor", any other approved absence reads "İzin". A viewer who
/// cannot see a colleague's request sees "İzin", which is all they need.
@riverpod
Set<String> sickLeaves(Ref ref) {
  final out = <String>{};
  for (final r in ref.watch(requestsProvider).value ?? const <ShiftRequest>[]) {
    final p = r.parsed;
    if (r.status != RequestStatus.approved || p == null || p.reason != 'sick') continue;
    if (p.intent != ReqIntent.absence && p.intent != ReqIntent.leaveRequest) continue;
    for (final d in p.resolvedDates) {
      out.add('${r.employeeId}|${isoDate(d)}');
    }
  }
  return out;
}

/// Season overtime per employee before the active week: published plans of
/// earlier weeks plus hand-entered overtime (overtime_log).
@riverpod
Map<String, double> seasonOvertime(Ref ref) {
  final week = ref.watch(activeWeekProvider);
  final list = ref.watch(schedulesProvider).value ?? const [];
  final log = ref.watch(overtimeLogProvider).value ?? const [];
  final latest = <DateTime, Schedule>{};
  for (final s in list) {
    if (!s.published || week == null || !s.weekStart.isBefore(week)) continue;
    final cur = latest[s.weekStart];
    if (cur == null || cur.version < s.version) latest[s.weekStart] = s;
  }
  final out = <String, double>{};
  for (final s in latest.values) {
    for (final e in s.plan.cells.keys) {
      out[e] = (out[e] ?? 0) + s.plan.weeklyOvertime(e);
    }
  }
  for (final o in log) {
    if (week != null && !o.date.isBefore(week)) continue;
    out[o.employeeId] = (out[o.employeeId] ?? 0) + o.hours;
  }
  return out;
}


/// UI language: Turkish or English. Until a choice is made in the account
/// menu, the device's own language decides: Turkish on a Turkish device,
/// English everywhere else. The choice is kept on the device.
@Riverpod(keepAlive: true)
class AppLocale extends _$AppLocale {
  static const _key = 'locale';

  @override
  Locale build() {
    // Read from the preferences loaded at start, so the first frame is
    // already in the chosen language.
    final saved = ref.watch(devicePrefsProvider)?.getString(_key);
    final device = PlatformDispatcher.instance.locale.languageCode;
    final code = switch (saved) {
      'en' || 'tr' => saved!,
      _ => device == 'tr' ? 'tr' : 'en',
    };
    AppLang.code = code;
    return Locale(code);
  }

  Future<void> toggle() async {
    final code = state.languageCode == 'tr' ? 'en' : 'tr';
    AppLang.code = code;
    state = Locale(code);
    await (ref.read(devicePrefsProvider) ?? await SharedPreferences.getInstance()).setString(_key, code);
  }
}

/// Every staff record, inactive ones included (settings screen).
@riverpod
Future<List<Employee>> staff(Ref ref) async {
  ref.watch(clubProvider);
  return ref.watch(backendProvider).staff();
}

/// Staff id -> e-mail of their account.
@riverpod
Future<Map<String, String>> staffAccounts(Ref ref) async {
  ref.watch(clubProvider);
  return ref.watch(backendProvider).accounts();
}
