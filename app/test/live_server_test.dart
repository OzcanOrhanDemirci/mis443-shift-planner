// Runs the app's data layer against a live PocketBase + engine (the local
// dev instance). Skipped unless the addresses and accounts are given:
//
//   flutter test test/live_server_test.dart \
//     --dart-define=PB_URL=http://127.0.0.1:8190 \
//     --dart-define=ENGINE_URL=http://127.0.0.1:8191 \
//     --dart-define=LIVE_MANAGER=<email>:<password> \
//     --dart-define=LIVE_EMPLOYEE=<email>:<password>
//
// It writes a draft and a published plan for 2026-07-20 and one request.
import 'package:flutter_test/flutter_test.dart';
import 'package:shiftplanner/core/data/backend.dart';
import 'package:shiftplanner/core/data/pb_backend.dart';
import 'package:shiftplanner/features/requests/domain/request.dart';
import 'package:shiftplanner/features/schedule/domain/plan.dart';

const pbUrl = String.fromEnvironment('PB_URL');
const engineUrl = String.fromEnvironment('ENGINE_URL');
const manager = String.fromEnvironment('LIVE_MANAGER');
const employee = String.fromEnvironment('LIVE_EMPLOYEE');

(String, String) _split(String s) {
  final i = s.indexOf(':');
  return (s.substring(0, i), s.substring(i + 1));
}

void main() {
  final skip = pbUrl.isEmpty || manager.isEmpty ? 'no live server given' : null;
  final week = DateTime(2026, 7, 20);

  test('manager: solve, validate, publish, parse, repair', () async {
    final b = PbBackend(pbUrl, engineUrl);
    final (email, pw) = _split(manager);
    final s = await b.signIn(email, pw);
    expect(s.isManager, isTrue);
    final club = await b.loadClub();
    expect(club.employees.length, greaterThanOrEqualTo(25));
    expect(club.employees.where((e) => !e.planned).length, 1);

    final r = await b.solve(WeekContext(weekStart: week));
    expect(r.plan.cells.length, club.employees.length);
    final existing = (await b.schedules()).where((x) => x.weekStart == week).map((x) => x.version);
    final v = existing.fold(0, (a, c) => a > c ? a : c) + 1;
    final saved = await b.saveSchedule(
      Schedule(id: '', weekStart: week, status: ScheduleStatus.draft, version: v, plan: r.plan,
          evaluation: r.evaluation, violations: r.violations, solverInfo: r.solverInfo),
      asNew: true,
    );
    expect(saved.id, isNotEmpty);

    // A hand edit that breaks H3 (no rest day) is caught by /validate.
    final e = club.planned.first;
    final off = r.plan.cells[e.id]!.indexWhere((a) => a.shift == Shift.off);
    final broken = r.plan.replace(e.id, off,
        r.plan.at(e.id, off)!.copyWith(shift: Shift.morning, position: e.mainPosition));
    final vs = await b.validate(broken);
    expect(vs.any((x) => x.rule == 'H3'), isTrue);

    final pub = await b.saveSchedule(saved.copyWith(status: ScheduleStatus.published));
    expect(pub.published, isTrue);

    final ece = club.byName('Ece')!;
    final parsed = await b.parseRequest('abi yarın gelemiyorum annem hastanede', 'Ece', DateTime(2026, 7, 23, 21, 30));
    expect(parsed.intent, ReqIntent.absence);
    final day = dateOnly(parsed.resolvedDates.first).difference(week).inDays;
    final rep = await b.repair(WeekContext(weekStart: week), r.plan, {
      'kind': 'personal', 'day': day, 'arrive_day': 3, 'arrive_hour': 21,
      'employee': ece.id, 'counterpart': null, 'other_day': null, 'message': '',
    });
    expect(rep.diff, isNotEmpty);
    final req = await b.saveRequest(
      ShiftRequest(
        id: '',
        employeeId: ece.id,
        rawText: 'abi yarın gelemiyorum annem hastanede',
        source: RequestSource.share,
        parsed: parsed,
        check: RequestCheck(accepted: rep.accepted, diff: rep.diff, violations: rep.violations, plan: rep.plan, baseScheduleId: pub.id),
        explanation: await b.explain({'employee': 'Ece', 'diff': [for (final d in rep.diff) d.toJson()], 'n_violations': rep.violations.length}),
        created: DateTime(2026, 7, 23, 21, 30),
      ),
      asNew: true,
    );
    expect(req.employeeId, ece.id);
    await b.signOut();
  }, skip: skip, timeout: const Timeout(Duration(minutes: 3)));

  test('employee: sees published plans and own requests only', () async {
    final b = PbBackend(pbUrl, engineUrl);
    final (email, pw) = _split(employee);
    final s = await b.signIn(email, pw);
    expect(s.isManager, isFalse);
    expect(s.employeeId, isNotNull);
    final list = await b.schedules();
    expect(list.every((x) => x.published), isTrue);
    final reqs = await b.requests();
    expect(reqs.every((r) => r.employeeId == s.employeeId || r.counterpartId == s.employeeId), isTrue);
    await b.signOut();
  }, skip: skip ?? (employee.isEmpty ? 'no employee account' : null));
}
