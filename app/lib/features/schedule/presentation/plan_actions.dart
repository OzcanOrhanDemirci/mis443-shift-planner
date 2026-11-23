import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/data/backend.dart';
import '../../../core/data/providers.dart';
import '../../requests/presentation/request_actions.dart' show approvedLeaves;
import '../domain/plan.dart';

part 'plan_actions.g.dart';

enum PlanBusy { none, solving, publishing, validating }

class PlanActionState {
  const PlanActionState({this.busy = PlanBusy.none, this.error, this.notice});
  final PlanBusy busy;
  final String? error;
  final String? notice;
}

/// Manager actions on the week's plan: build it with the engine, publish
/// it (the manager's approval), and hand edits checked by /validate.
@Riverpod(keepAlive: true)
class PlanActions extends _$PlanActions {
  @override
  PlanActionState build() => const PlanActionState();

  Backend get _b => ref.read(backendProvider);

  WeekContext _context(DateTime week) {
    final season = ref.read(seasonOvertimeProvider);
    final schedules = ref.read(schedulesProvider).value ?? const [];
    // Rolling-rest input: the last six days of the previous week's plan.
    final prev = schedules.where((s) => s.weekStart == week.subtract(const Duration(days: 7))).toList()
      ..sort((a, b) => a.version.compareTo(b.version));
    Map<String, List<int>>? tail;
    if (prev.isNotEmpty) {
      const codes = {Shift.off: 0, Shift.morning: 1, Shift.evening: 2, Shift.night: 3, Shift.leave: 4};
      tail = {
        for (final e in prev.last.plan.cells.entries) e.key: [for (final a in e.value.sublist(1)) codes[a.shift]!],
      };
    }
    final leaves = approvedLeaves(ref.read(requestsProvider).value ?? const [], week, ref.read(clubProvider).value);
    return WeekContext(weekStart: week, seasonOtSoFar: season, prevTail: tail, approvedLeaves: leaves);
  }

  Future<void> solve(DateTime week) async {
    state = const PlanActionState(busy: PlanBusy.solving);
    try {
      final r = await _b.solve(_context(week));
      final current = ref.read(currentScheduleProvider);
      final version = (current?.weekStart == week ? current!.version : 0) + 1;
      final s = Schedule(
        id: '',
        weekStart: week,
        status: ScheduleStatus.draft,
        version: version,
        plan: r.plan,
        evaluation: r.evaluation,
        violations: r.violations,
        solverInfo: r.solverInfo,
      );
      final saved = await _b.saveSchedule(s, asNew: true);
      await _b.audit('solve', saved.id, {'version': version, 'violations': r.violations.length});
      ref.invalidate(schedulesProvider);
      state = const PlanActionState(notice: 'solved');
    } on BackendError catch (e) {
      state = PlanActionState(error: e.message);
    } catch (e) {
      state = PlanActionState(error: '$e');
    }
  }

  Future<void> publish(Schedule s) async {
    if (s.violations.isNotEmpty) {
      state = const PlanActionState(error: 'blocked');
      return;
    }
    state = const PlanActionState(busy: PlanBusy.publishing);
    try {
      await _b.saveSchedule(s.copyWith(status: ScheduleStatus.published));
      await _b.audit('publish', s.id, {'version': s.version});
      ref.invalidate(schedulesProvider);
      state = const PlanActionState(notice: 'published');
    } on BackendError catch (e) {
      state = PlanActionState(error: e.message);
    }
  }

  /// Change one cell. A published plan is never edited in place: the edit
  /// opens a new draft version, so what the team sees stays as approved.
  Future<void> edit(Schedule s, String employeeId, int day, Assignment next) async {
    state = const PlanActionState(busy: PlanBusy.validating);
    try {
      final plan = s.plan.replace(employeeId, day, next);
      final violations = await _b.validate(plan);
      final base = s.published
          ? s.copyWith(status: ScheduleStatus.draft, version: s.version + 1)
          : s;
      final saved = await _b.saveSchedule(
        base.copyWith(plan: plan, violations: violations),
        asNew: s.published,
      );
      await _b.audit('edit', saved.id, {
        'employee': employeeId,
        'day': day,
        'from': s.plan.at(employeeId, day)?.toJson(),
        'to': next.toJson(),
      });
      ref.invalidate(schedulesProvider);
      state = const PlanActionState();
    } on BackendError catch (e) {
      state = PlanActionState(error: e.message);
    }
  }

  void clear() => state = const PlanActionState();
}
