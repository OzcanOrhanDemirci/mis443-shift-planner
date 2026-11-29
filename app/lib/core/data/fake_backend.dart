import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../../features/club/domain/club.dart';
import '../../features/requests/domain/request.dart';
import '../../features/schedule/domain/plan.dart';
import '../util/lang.dart';
import 'backend.dart';
import 'local_rules.dart';

/// In-memory backend seeded from the sample beach club and eight weeks the
/// engine's GA solved offline (assets/data). Lets every screen run without
/// the servers; anything it "computes" is a stand-in, marked as such in
/// [isFake], and the real engine replaces it once PB_URL is set.
class FakeBackend implements Backend {
  FakeBackend();

  @override
  bool get isFake => true;

  final _sessionCtl = StreamController<Session?>.broadcast();
  final _changes = StreamController<String>.broadcast();
  Session? _session;
  Club? _club;
  final List<Schedule> _schedules = [];
  final List<ShiftRequest> _requests = [];
  final List<OvertimeEntry> _overtime = [];
  List<SolveResult> _season = const [];
  List<Employee> _staff = const [];
  final Map<String, String> _accounts = {};
  var _seq = 100;
  bool _seeded = false;

  String _id(String p) => '$p${_seq++}';

  Future<void> _seed() async {
    if (_seeded) return;
    _seeded = true;
    final settings = jsonDecode(await rootBundle.loadString('assets/data/beach_club.json'))
        as Map<String, dynamic>;
    final config = ClubConfig.fromSettings(settings);
    final employees = [
      for (final e in settings['employees'] as List) Employee.fromScenario((e as Map).cast()),
    ];
    _staff = employees;
    _club = Club(id: 'biz1', name: 'Örnek Beach Club', config: config, employees: employees);
    final season = jsonDecode(await rootBundle.loadString('assets/data/sample_season.json'))
        as Map<String, dynamic>;
    _season = [
      for (final w in season['weeks'] as List) SolveResult.fromJson((w as Map).cast()),
    ];
    for (final (i, w) in _season.indexed) {
      final last = i == _season.length - 1;
      _schedules.add(Schedule(
        id: _id('s'),
        weekStart: w.plan.weekStart,
        status: last ? ScheduleStatus.draft : ScheduleStatus.published,
        version: 1,
        plan: w.plan,
        evaluation: w.evaluation,
        violations: w.violations,
        solverInfo: w.solverInfo,
        createdBy: 'u-owner',
        updated: w.plan.weekStart.subtract(const Duration(days: 3)),
      ));
    }
    _seedRequests(_schedules.last);
  }

  void _seedRequests(Schedule current) {
    final c = _club!;
    final kaan = c.byName('Kaan')!, irem = c.byName('İrem')!;
    final ece = c.byName('Ece')!, zeynep = c.byName('Zeynep')!, can = c.byName('Can')!;
    final ws = current.weekStart;
    // Kaan (Saturday evening) and İrem (Saturday morning) trade shifts.
    final swapped = _swap(current.plan, kaan.id, 5, irem.id, 5);
    _requests.addAll([
      ShiftRequest(
        id: _id('r'),
        employeeId: kaan.id,
        counterpartId: irem.id,
        rawText:
            "Cumartesi akşam kuzenimin düğünü var. İrem'le vardiyamızı değişebilir miyiz, ben sabaha geleyim o akşama kalsın?",
        source: RequestSource.share,
        status: RequestStatus.counterpartAccepted,
        parsed: ParsedRequest(
          intent: ReqIntent.swap,
          employee: 'Kaan',
          counterpart: 'İrem',
          dateExpressions: const ['Cumartesi akşam'],
          resolvedDates: [ws.add(const Duration(days: 5))],
          shift: 'EVENING',
          reason: 'family',
          urgency: 'future',
          confidence: .91,
        ),
        check: RequestCheck(
          accepted: true,
          diff: [
            DiffRow('Kaan', 5, _fmt(current.plan.at(kaan.id, 5)!), _fmt(swapped.at(kaan.id, 5)!)),
            DiffRow('İrem', 5, _fmt(current.plan.at(irem.id, 5)!), _fmt(swapped.at(irem.id, 5)!)),
          ],
          violations: const [],
          plan: swapped,
          baseScheduleId: current.id,
        ),
        explanation:
            'Kaan cumartesi sabah, İrem akşam çalışır. İkisinin de haftası 45 saatte kalıyor, izin günleri yerinde; 15 kuralın hepsi sağlanıyor.',
        explanationEn:
            'Kaan works Saturday morning and İrem works Saturday evening. Both stay at 45 hours and keep their days off. All 15 rules hold.',
        created: ws.add(const Duration(days: 4, hours: 10, minutes: 42)),
      ),
      ShiftRequest(
        id: _id('r'),
        employeeId: ece.id,
        rawText: 'abi yarın gelemiyorum annem hastanede',
        source: RequestSource.share,
        status: RequestStatus.pending,
        parsed: ParsedRequest(
          intent: ReqIntent.absence,
          employee: 'Ece',
          dateExpressions: const ['yarın'],
          resolvedDates: [ws.add(const Duration(days: 5))],
          shift: 'MORNING',
          reason: 'family',
          urgency: 'next_day',
          confidence: .86,
        ),
        created: ws.add(const Duration(days: 4, hours: 9, minutes: 5)),
      ),
      ShiftRequest(
        id: _id('r'),
        employeeId: zeynep.id,
        rawText: 'haftaya salı izin alabilir miyim düğün var',
        source: RequestSource.app,
        status: RequestStatus.pending,
        created: ws.add(const Duration(days: 3, hours: 18, minutes: 20)),
      ),
      ShiftRequest(
        id: _id('r'),
        employeeId: can.id,
        rawText: 'yarın akşam ben kalabilirim ekstra',
        source: RequestSource.app,
        status: RequestStatus.approved,
        parsed: ParsedRequest(
          intent: ReqIntent.overtimeOffer,
          employee: 'Can',
          dateExpressions: const ['yarın akşam'],
          resolvedDates: [ws.add(const Duration(days: 2))],
          shift: 'EVENING',
          urgency: 'next_day',
          confidence: .88,
        ),
        decidedBy: 'u-owner',
        decidedAt: ws.add(const Duration(days: 1, hours: 20)),
        created: ws.add(const Duration(days: 1, hours: 19, minutes: 12)),
      ),
    ]);
    // Overtime entered by hand earlier in the season (sample figures).
    for (final (name, h) in [('Hüseyin', 12.0), ('Mehmet', 8.0), ('Ali', 10.0), ('Deniz', 6.0)]) {
      _overtime.add(OvertimeEntry(c.byName(name)!.id, DateTime(2026, 6, 20), h));
    }
  }

  static String _fmt(Assignment a) {
    if (!a.shift.works) return a.shift.code;
    return '${a.shift.code}/${a.position}${a.overtimeH > 0 ? '+${a.overtimeH}h' : ''}';
  }

  WeekPlan _swap(WeekPlan p, String a, int da, String b, int db) {
    final ca = p.at(a, da)!, cb = p.at(b, db)!;
    return p
        .replace(a, da, Assignment(employeeId: a, date: ca.date, shift: cb.shift, position: cb.position, overtimeH: cb.overtimeH))
        .replace(b, db, Assignment(employeeId: b, date: cb.date, shift: ca.shift, position: ca.position, overtimeH: ca.overtimeH));
  }

  // ------------------------------------------------------------------ auth
  @override
  Session? get session => _session;

  @override
  Stream<Session?> get sessionChanges => _sessionCtl.stream;

  @override
  Future<Session> signIn(String email, String password) async {
    await _seed();
    final local = email.split('@').first.trim();
    if (local.isEmpty || password.isEmpty) {
      throw BackendError(AppLang.l10n.credentialsRequired);
    }
    final emp = _club!.employees
        .where((e) => !e.isOwner && foldTr(e.name) == foldTr(local))
        .firstOrNull;
    final s = emp == null
        ? Session(userId: 'u-owner', name: 'Hakan', email: email, role: UserRole.manager, businessId: 'biz1', employeeId: _club!.owner?.id)
        : Session(userId: 'u-${emp.id}', name: emp.name, email: email, role: UserRole.employee, businessId: 'biz1', employeeId: emp.id);
    _session = s;
    _sessionCtl.add(s);
    return s;
  }

  @override
  Future<Session> signUpManager({
    required String name,
    required String email,
    required String password,
    required String businessName,
    required bool withSample,
  }) async {
    await _seed();
    _club = Club(id: 'biz1', name: businessName, config: _club!.config, employees: _club!.employees);
    final s = Session(userId: 'u-owner', name: name, email: email, role: UserRole.manager, businessId: 'biz1', employeeId: _club!.owner?.id);
    _session = s;
    _sessionCtl.add(s);
    return s;
  }

  @override
  Future<void> restore() async {}

  @override
  Future<void> signOut() async {
    _session = null;
    _sessionCtl.add(null);
  }

  // --------------------------------------------------------------- records
  @override
  Stream<String> get changes => _changes.stream;

  @override
  Future<Club> loadClub() async {
    await _seed();
    return _club!;
  }

  @override
  Future<List<Schedule>> schedules() async {
    await _seed();
    final mine = _session?.isManager ?? false;
    return [for (final s in _schedules) if (mine || s.published) s];
  }

  @override
  Future<Schedule> saveSchedule(Schedule s, {bool asNew = false}) async {
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final out = asNew ? s.copyWith(id: _id('s'), updated: DateTime.now()) : s.copyWith(updated: DateTime.now());
    final i = _schedules.indexWhere((x) => x.id == out.id);
    if (i >= 0) {
      _schedules[i] = out;
    } else {
      _schedules.add(out);
    }
    _changes.add('schedules');
    return out;
  }

  @override
  Future<List<ShiftRequest>> requests() async {
    await _seed();
    final s = _session;
    if (s == null || s.isManager) return List.of(_requests);
    return [
      for (final r in _requests)
        if (r.employeeId == s.employeeId || r.counterpartId == s.employeeId) r,
    ];
  }

  @override
  Future<ShiftRequest> saveRequest(ShiftRequest r, {bool asNew = false}) async {
    var out = asNew ? r.copyWith(id: _id('r')) : r;
    final i = _requests.indexWhere((x) => x.id == out.id);
    final check = r.check;
    // Keep both versions of the explanation so an existing request follows
    // the account's language switch. A decision alone leaves its text intact.
    if (check != null && (r.explanation?.isNotEmpty ?? false) &&
        (i < 0 || _requests[i].check != check)) {
      final who = _club?.byId(r.employeeId)?.name;
      final changes = check.diff.length;
      final violations = check.violations.length;
      out = out.copyWith(
        explanation: _explain(who, changes, violations, english: false),
        explanationEn: _explain(who, changes, violations, english: true),
      );
    }
    if (i >= 0) {
      _requests[i] = out;
    } else {
      _requests.insert(0, out);
    }
    _changes.add('requests');
    return out;
  }

  // -------------------------------------------------------------- settings
  @override
  Future<List<Employee>> staff() async {
    await _seed();
    return List.of(_staff);
  }

  void _syncClub() {
    _club = Club(id: _club!.id, name: _club!.storedName, config: _club!.config, employees: [for (final e in _staff) if (e.active) e]);
  }

  @override
  Future<Employee> saveEmployee(Employee e, {bool asNew = false}) async {
    await _seed();
    final out = asNew ? e.copyWith(id: 'e${_seq++}') : e;
    final i = _staff.indexWhere((x) => x.id == out.id);
    _staff = [..._staff];
    if (i >= 0) {
      _staff[i] = out;
    } else {
      _staff.add(out);
    }
    _syncClub();
    _changes.add('employees');
    return out;
  }

  @override
  Future<void> renameBusiness(String name) async {
    await _seed();
    _club = Club(id: _club!.id, name: name, config: _club!.config, employees: _club!.employees);
    _changes.add('employees');
  }

  @override
  Future<Map<String, String>> accounts() async => Map.of(_accounts);

  @override
  Future<void> createEmployeeAccount(Employee e, String email, String password) async {
    if (password.length < 8) throw BackendError(AppLang.l10n.passwordShort);
    _accounts[e.id] = email;
    _changes.add('employees');
  }

  @override
  Future<void> setRequestStatus(String id, RequestStatus status) async {
    final i = _requests.indexWhere((x) => x.id == id);
    if (i >= 0) _requests[i] = _requests[i].copyWith(status: status);
    _changes.add('requests');
  }

  @override
  Future<List<OvertimeEntry>> overtimeLog() async {
    await _seed();
    return List.of(_overtime);
  }

  @override
  Future<void> audit(String action, String target, Map<String, dynamic> diff) async {}

  // ---------------------------------------------------------------- engine
  @override
  Future<SolveResult> solve(WeekContext week, {String method = 'memetic_ga', int seed = 0}) async {
    await _seed();
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    final hit = _season.where((w) => w.plan.weekStart == week.weekStart).firstOrNull;
    if (hit != null) return hit;
    // Another week: reuse the closest solved week, moved to the new dates.
    final src = _season.last;
    final moved = WeekPlan(week.weekStart, {
      for (final e in src.plan.cells.entries)
        e.key: [
          for (var d = 0; d < 7; d++)
            Assignment(
              employeeId: e.key,
              date: week.weekStart.add(Duration(days: d)),
              shift: e.value[d].shift,
              position: e.value[d].position,
              overtimeH: e.value[d].overtimeH,
            ),
        ],
    });
    return SolveResult(moved, src.evaluation, const [], {...src.solverInfo, 'fake': true});
  }

  @override
  Future<List<Violation>> validate(WeekPlan plan) async {
    await _seed();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return LocalRules(_club!).check(plan);
  }

  @override
  Future<List<FatigueReading>> fatigue(WeekContext week, WeekPlan plan) async => const [];

  @override
  Future<Evaluation?> evaluate(WeekContext week, WeekPlan plan) async => null;

  @override
  Future<RepairResult> repair(WeekContext week, WeekPlan plan, Map<String, dynamic> event) async {
    await _seed();
    await Future<void>.delayed(const Duration(milliseconds: 900));
    final emp = _club!.byName(event['employee'] as String?);
    final day = (event['day'] as num?)?.toInt() ?? 0;
    if (emp == null) return RepairResult(plan, const [], true, await validate(plan));
    final before = plan.at(emp.id, day)!;
    var next = plan.replace(emp.id, day, before.copyWith(shift: Shift.leave, clearPosition: true, overtimeH: 0));
    final diff = [DiffRow(emp.name, day, _fmt(before), 'LEAVE')];
    // Cover the gap with an eligible colleague who is off that day and has
    // another rest day left in the week.
    if (before.shift.works && before.position != null) {
      for (final c in _club!.planned) {
        final a = next.at(c.id, day);
        if (c.id == emp.id || a == null || a.shift != Shift.off) continue;
        if (!c.positions.contains(before.position)) continue;
        final other = [for (var d = 0; d < 7; d++) if (d != day) d]
            .where((d) => next.at(c.id, d)!.shift.works && d != day)
            .toList();
        if (other.isEmpty) continue;
        final restDay = other.last;
        final rest = next.at(c.id, restDay)!;
        next = next
            .replace(c.id, day, a.copyWith(shift: before.shift, position: before.position))
            .replace(c.id, restDay, rest.copyWith(shift: Shift.off, clearPosition: true, overtimeH: 0));
        diff
          ..add(DiffRow(c.name, day, 'OFF', _fmt(next.at(c.id, day)!)))
          ..add(DiffRow(c.name, restDay, _fmt(rest), 'OFF'));
        break;
      }
    }
    final v = LocalRules(_club!).check(next);
    return RepairResult(next, diff, v.isEmpty, v);
  }

  @override
  Future<ParsedRequest> parseRequest(String message, String sender, DateTime sentAt) async {
    await _seed();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return LocalParser(_club!).parse(message, sender, sentAt);
  }

  @override
  Future<String> explain(Map<String, dynamic> facts) async {
    final request = facts['request'] as Map?;
    final changes = (facts['changes'] as List?)?.length ?? 0;
    final violations = (facts['violations'] as List?)?.length ?? 0;
    return _explain(request?['employee'] as String?, changes, violations, english: AppLang.en);
  }

  String _explain(String? employee, int changes, int violations, {required bool english}) {
    if (english) {
      final who = employee ?? 'the employee';
      if (changes == 0) return 'No change to the plan is needed for $who.';
      final assignments = changes == 1 ? 'one assignment' : '$changes assignments';
      final result = switch (violations) {
        0 => 'All 15 rules hold.',
        1 => 'Fix the rule violation before approval.',
        _ => 'Fix the $violations rule violations before approval.',
      };
      return 'The proposal changes $assignments to address the request from $who. $result';
    }
    final who = employee ?? 'Çalışan';
    if (changes == 0) return '$who için planda değişiklik gerekmiyor.';
    return '$who için $changes hücre değişiyor. '
        '${violations == 0 ? '15 kuralın hepsi sağlanıyor.' : '$violations kural ihlali var, onaydan önce düzeltilmeli.'}';
  }
}

/// Lowercase ASCII fold of Turkish letters, for matching names to e-mails.
String foldTr(String s) {
  const map = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'İ': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'Ç': 'c', 'Ğ': 'g', 'Ö': 'o', 'Ş': 's', 'Ü': 'u'};
  final b = StringBuffer();
  for (final ch in s.split('')) {
    b.write(map[ch] ?? ch.toLowerCase());
  }
  return b.toString();
}
