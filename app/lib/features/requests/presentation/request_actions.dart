import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/data/backend.dart';
import '../../../core/data/providers.dart';
import '../../../core/util/format.dart';
import '../../../core/util/lang.dart';
import '../../schedule/domain/plan.dart';
import '../domain/request.dart';
import 'request_card.dart' show diffCell, intentName, isSickLeave, reasonName;

part 'request_actions.g.dart';

class RequestActionState {
  const RequestActionState({this.busyId, this.step, this.error});
  final String? busyId;

  /// What is running: parse, check, approve, reject, accept.
  final String? step;
  final String? error;
  bool busy(String id) => busyId == id;
}

/// The request flow: message -> /parse-request -> rule check and repair
/// proposal -> (swap: counterpart accepts) -> manager approves, which
/// writes a new plan version.
@Riverpod(keepAlive: true)
class RequestActions extends _$RequestActions {
  @override
  RequestActionState build() => const RequestActionState();

  Backend get _b => ref.read(backendProvider);

  /// A new request from free text (typed, pasted or shared from WhatsApp).
  Future<ShiftRequest?> submit({required String text, required String employeeId, required RequestSource source}) async {
    state = const RequestActionState(busyId: 'new', step: 'parse');
    try {
      final club = await ref.read(clubProvider.future);
      final sender = club.byId(employeeId)!;
      final now = ref.read(clockProvider);
      final parsed = await _b.parseRequest(text.trim(), sender.name, now);
      final counterpart = club.byName(parsed.counterpart);
      var r = ShiftRequest(
        id: '',
        employeeId: employeeId,
        counterpartId: counterpart?.id,
        rawText: text.trim(),
        source: source,
        parsed: parsed,
        status: parsed.needsClarification ? RequestStatus.needsClarification : RequestStatus.pending,
        created: now,
      );
      r = await _b.saveRequest(r, asNew: true);
      await _b.audit('request', r.id, {'intent': parsed.toJson()['intent']});
      // Only a manager may run the repair and write the check (schema rules);
      // an employee's request is checked when the manager opens it.
      if (!r.needsClarification && (ref.read(authProvider)?.isManager ?? false)) {
        state = RequestActionState(busyId: r.id, step: 'check');
        r = await _checkAndSave(r);
      }
      ref.invalidate(requestsProvider);
      state = const RequestActionState();
      return r;
    } on BackendError catch (e) {
      state = RequestActionState(error: e.message);
      return null;
    }
  }

  /// Parse a request that has only raw text so far.
  Future<void> parse(ShiftRequest r) async {
    state = RequestActionState(busyId: r.id, step: 'parse');
    try {
      final club = await ref.read(clubProvider.future);
      final sender = club.byId(r.employeeId)!;
      final parsed = await _b.parseRequest(r.rawText, sender.name, r.created);
      var next = r.copyWith(
        parsed: parsed,
        counterpartId: club.byName(parsed.counterpart)?.id,
        status: parsed.needsClarification ? RequestStatus.needsClarification : r.status,
      );
      state = RequestActionState(busyId: r.id, step: 'check');
      next = await _checkAndSave(next);
      ref.invalidate(requestsProvider);
      state = const RequestActionState();
    } on BackendError catch (e) {
      state = RequestActionState(error: e.message);
    }
  }

  /// The manager corrected what was understood; check again.
  Future<void> updateParsed(ShiftRequest r, ParsedRequest parsed) async {
    state = RequestActionState(busyId: r.id, step: 'check');
    try {
      final club = await ref.read(clubProvider.future);
      final person = club.byName(parsed.employee);
      final counterpart = parsed.intent == ReqIntent.swap ? club.byName(parsed.counterpart) : null;
      var next = r.copyWith(
        parsed: parsed,
        employeeId: parsed.needsClarification ? null : person?.id,
        counterpartId: counterpart?.id,
        clearCounterpart: counterpart == null,
        status: parsed.needsClarification
            ? RequestStatus.needsClarification
            : (r.status == RequestStatus.needsClarification ? RequestStatus.pending : r.status),
      );
      next = await _checkAndSave(next);
      ref.invalidate(requestsProvider);
      state = const RequestActionState();
    } on BackendError catch (e) {
      state = RequestActionState(error: e.message);
    }
  }

  Future<void> recheck(ShiftRequest r) => updateParsed(r, r.parsed!);

  static bool canConfirmClarification(ParsedRequest parsed, Club club) {
    final person = club.byName(parsed.employee);
    if (person == null || parsed.resolvedDates.isEmpty) return false;
    if (parsed.intent != ReqIntent.swap) return true;
    final counterpart = club.byName(parsed.counterpart);
    return counterpart != null && counterpart.id != person.id;
  }

  Future<ShiftRequest> _checkAndSave(ShiftRequest r) async {
    if (r.needsClarification) {
      return _b.saveRequest(r.copyWith(clearCheck: true, explanation: ''));
    }
    final check = await _check(r);
    var next = r.copyWith(check: check);
    // Nothing to explain when the check proposes no change.
    if (check != null && check.diff.isEmpty) {
      next = next.copyWith(explanation: '');
    } else if (check != null) {
      final club = await ref.read(clubProvider.future);
      final emp = club.byId(r.employeeId);
      final l = AppLang.l10n;
      final p = r.parsed;
      final days = dayLong(l);
      final date = p == null || p.resolvedDates.isEmpty ? null : p.resolvedDates.first;
      String cell(DiffRow d, String code) =>
          diffCell(l, club.config, code, sick: isSickLeave(r) && d.employee == emp?.name, forText: true);
      try {
        // The facts in the words the screen uses, so that the text reads
        // like the table above it: day names (not day numbers), the cells
        // as their chips say them, the request itself, and the outcome of
        // the rule check as a phrase rather than a zero.
        final text = await _b.explain({
          'request': {
            'employee': emp?.name,
            if (p != null) 'wants': intentName(l, p.intent),
            if (club.byId(r.counterpartId) != null) 'with': club.byId(r.counterpartId)!.name,
            if (date != null) 'weekday': days[date.weekday - 1],
            if (p?.reason != null) 'reason': reasonName(l, p!.reason),
          },
          'changes': [
            for (final d in check.diff)
              {'employee': d.employee, 'weekday': days[d.day.clamp(0, 6)], 'from': cell(d, d.from), 'to': cell(d, d.to)},
          ],
          if (check.violations.isEmpty)
            'rule_check': l.factNoViolation
          else
            'violations': [for (final v in check.violations.take(5)) v.message],
        });
        next = next.copyWith(explanation: text);
      } on BackendError {
        // The explanation is a courtesy; the check itself stands without it.
      }
    }
    return _b.saveRequest(next);
  }

  /// Rule check and proposed change for a request against the plan of the
  /// week its date falls in.
  Future<RequestCheck?> _check(ShiftRequest r) async {
    final p = r.parsed;
    if (p == null || p.resolvedDates.isEmpty) return null;
    final club = await ref.read(clubProvider.future);
    final date = dateOnly(p.resolvedDates.first);
    final week = mondayOf(date);
    final schedules = (await ref.read(schedulesProvider.future)).where((s) => s.weekStart == week).toList()
      ..sort((a, b) => a.version.compareTo(b.version));
    if (schedules.isEmpty) {
      return const RequestCheck(accepted: true, diff: [], violations: []);
    }
    final base = schedules.last;
    final day = date.difference(week).inDays;
    final emp = club.byId(r.employeeId)!;
    switch (p.intent) {
      case ReqIntent.swap:
        final other = club.byId(r.counterpartId);
        if (other == null) return null;
        final otherDay = p.resolvedDates.length > 1 ? dateOnly(p.resolvedDates[1]).difference(week).inDays : day;
        if (otherDay < 0 || otherDay > 6) return null;
        final a = base.plan.at(emp.id, day)!, b = base.plan.at(other.id, otherDay)!;
        final plan = base.plan
            .replace(emp.id, day, Assignment(employeeId: emp.id, date: a.date, shift: b.shift, position: b.position, overtimeH: b.overtimeH))
            .replace(other.id, otherDay,
                Assignment(employeeId: other.id, date: b.date, shift: a.shift, position: a.position, overtimeH: a.overtimeH));
        final v = await _b.validate(plan);
        return RequestCheck(
          accepted: v.length <= base.violations.length,
          diff: [
            DiffRow(emp.name, day, engineCell(a), engineCell(plan.at(emp.id, day)!)),
            DiffRow(other.name, otherDay, engineCell(b), engineCell(plan.at(other.id, otherDay)!)),
          ],
          violations: v,
          plan: plan,
          baseScheduleId: base.id,
        );
      case ReqIntent.absence || ReqIntent.leaveRequest:
        // The record's created time is the server's clock; a pinned demo
        // clock (or a skewed device) must not freeze the whole week.
        final now = ref.read(clockProvider);
        final sent = r.created.isAfter(now) ? now : r.created;
        final arriveDay = dateOnly(sent).difference(week).inDays;
        final event = {
          'kind': p.reason == 'sick' ? 'sickness' : 'personal',
          'day': day,
          'arrive_day': arriveDay < 0 ? 0 : (arriveDay > 6 ? 6 : arriveDay),
          'arrive_hour': arriveDay < 0 ? 0 : sent.hour,
          'employee': emp.name,
          'counterpart': null,
          'other_day': null,
          'message': '',
        };
        final res = await _b.repair(_week(week), base.plan, event);
        return RequestCheck(
          accepted: res.accepted,
          diff: res.diff,
          violations: res.violations,
          plan: res.plan,
          baseScheduleId: base.id,
        );
      default:
        return RequestCheck(accepted: true, diff: const [], violations: const [], baseScheduleId: base.id);
    }
  }

  WeekContext _week(DateTime week) => WeekContext(
        weekStart: week,
        seasonOtSoFar: ref.read(seasonOvertimeProvider),
        approvedLeaves: approvedLeaves(ref.read(requestsProvider).value ?? const [], week, ref.read(clubProvider).value),
      );

  Future<void> counterpartAnswer(ShiftRequest r, bool accept) async {
    state = RequestActionState(busyId: r.id, step: accept ? 'accept' : 'reject');
    try {
      await _b.setRequestStatus(r.id, accept ? RequestStatus.counterpartAccepted : RequestStatus.counterpartDeclined);
      await _b.audit(accept ? 'swap_accept' : 'swap_decline', r.id, const {});
      ref.invalidate(requestsProvider);
      state = const RequestActionState();
    } on BackendError catch (e) {
      state = RequestActionState(error: e.message);
    }
  }

  /// Manager approval: the proposed plan becomes a new version of the week.
  Future<void> approve(ShiftRequest r) async {
    if (r.needsClarification) return;
    state = RequestActionState(busyId: r.id, step: 'approve');
    try {
      final s = ref.read(authProvider);
      final c = r.check;
      if (c?.plan != null && c!.diff.isNotEmpty) {
        final list = await ref.read(schedulesProvider.future);
        final base = list.where((x) => x.id == c.baseScheduleId).firstOrNull;
        if (base != null) {
          final ofWeek = list.where((x) => x.weekStart == base.weekStart).map((x) => x.version);
          // The week got a newer version since this request was checked
          // (another request was approved meanwhile). Applying the old
          // proposal would silently undo that change: check again against
          // the plan as it is now and let the manager see the result first.
          if (ofWeek.any((v) => v > base.version)) {
            state = RequestActionState(busyId: r.id, step: 'check');
            await _checkAndSave(r);
            ref.invalidate(requestsProvider);
            state = RequestActionState(error: AppLang.l10n.errPlanChanged);
            return;
          }
          final version = ofWeek.fold(0, (a, b) => a > b ? a : b) + 1;
          // The new version gets its own figures; the base's would be stale.
          final evaluation = await _b.evaluate(weekContextOf(ref, base.weekStart), c.plan!);
          final saved = await _b.saveSchedule(
            base.copyWith(version: version, plan: c.plan, evaluation: evaluation, violations: c.violations, solverInfo: {
              ...base.solverInfo,
              'source': 'request',
              'request': r.id,
            }),
            asNew: true,
          );
          await _b.audit('approve_plan', saved.id, {'request': r.id, 'diff': [for (final d in c.diff) d.toJson()]});
          ref.invalidate(schedulesProvider);
        }
      }
      await _b.saveRequest(r.copyWith(status: RequestStatus.approved, decidedBy: s?.userId, decidedAt: DateTime.now()));
      await _b.audit('approve', r.id, const {});
      ref.invalidate(requestsProvider);
      state = const RequestActionState();
    } on BackendError catch (e) {
      state = RequestActionState(error: e.message);
    }
  }

  Future<void> reject(ShiftRequest r) async {
    state = RequestActionState(busyId: r.id, step: 'reject');
    try {
      final s = ref.read(authProvider);
      await _b.saveRequest(r.copyWith(status: RequestStatus.rejected, decidedBy: s?.userId, decidedAt: DateTime.now()));
      await _b.audit('reject', r.id, const {});
      ref.invalidate(requestsProvider);
      state = const RequestActionState();
    } on BackendError catch (e) {
      state = RequestActionState(error: e.message);
    }
  }

  void clearError() => state = const RequestActionState();
}

/// Engine form of a cell, as /repair writes diffs: MORNING/KITCHEN+1h.
String engineCell(Assignment a) {
  if (!a.shift.works) return a.shift.code;
  return '${a.shift.code}/${a.position}${a.overtimeH > 0 ? '+${a.overtimeH}h' : ''}';
}

/// The week context the engine scores a plan of [week] in: season overtime
/// so far, approved leaves, and the last six days of the previous week's
/// plan (rolling rest, evening-to-morning turnarounds).
WeekContext weekContextOf(Ref ref, DateTime week) {
  final schedules = ref.read(schedulesProvider).value ?? const <Schedule>[];
  final prev = schedules.where((s) => s.weekStart == week.subtract(const Duration(days: 7))).toList()
    ..sort((a, b) => a.version.compareTo(b.version));
  Map<String, List<int>>? tail;
  if (prev.isNotEmpty) {
    const codes = {Shift.off: 0, Shift.morning: 1, Shift.evening: 2, Shift.night: 3, Shift.leave: 4};
    tail = {
      for (final e in prev.last.plan.cells.entries) e.key: [for (final a in e.value.sublist(1)) codes[a.shift]!],
    };
  }
  return WeekContext(
    weekStart: week,
    seasonOtSoFar: ref.read(seasonOvertimeProvider),
    prevTail: tail,
    approvedLeaves: approvedLeaves(ref.read(requestsProvider).value ?? const [], week, ref.read(clubProvider).value),
  );
}

/// Approved absences and leaves of a week, for the engine's week context.
Map<String, List<int>> approvedLeaves(List<ShiftRequest> requests, DateTime week, Club? club) {
  final out = <String, List<int>>{};
  for (final r in requests) {
    final p = r.parsed;
    if (r.status != RequestStatus.approved || p == null) continue;
    if (p.intent != ReqIntent.absence && p.intent != ReqIntent.leaveRequest) continue;
    for (final d in p.resolvedDates) {
      final i = dateOnly(d).difference(week).inDays;
      if (i >= 0 && i < 7) (out[r.employeeId] ??= []).add(i);
    }
  }
  return out;
}
