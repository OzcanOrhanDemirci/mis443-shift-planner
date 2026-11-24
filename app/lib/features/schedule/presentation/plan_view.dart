import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/data/backend.dart';
import '../../../core/data/providers.dart';
import '../domain/coverage.dart';
import '../domain/plan.dart';

part 'plan_view.g.dart';

/// Everything the plan screens read, derived once per schedule.
class PlanView {
  PlanView(this.club, this.schedule, this.now, {this.sickLeaves = const {}})
      : coverage = Coverage(schedule.plan, club.config, club.employees);

  /// See [sickLeavesProvider].
  final Set<String> sickLeaves;

  /// The leave cell of this person and day is their own sick leave.
  bool sickAt(String employeeId, int day) => sickLeaves.contains('$employeeId|${isoDate(plan.day(day))}');

  final Club club;
  final Schedule schedule;
  final DateTime now;
  final Coverage coverage;

  WeekPlan get plan => schedule.plan;

  /// Day index of "now" if it falls in this week.
  int? get todayIndex {
    final d = dateOnly(now).difference(plan.weekStart).inDays;
    return d >= 0 && d < 7 ? d : null;
  }

  bool get live => todayIndex != null;

  /// The moment the floor views open on: now in a live week, else the
  /// concept's Friday 14:00 (two shifts overlap, the busiest hour).
  (int, int) get focus => live ? (todayIndex!, now.hour * 60 + now.minute) : (4, 14 * 60);

  List<Violation> violationsAt(String employeeId, int day) => [
        for (final v in schedule.violations)
          if (v.employeeId == employeeId && v.day == day) v,
      ];

  List<Violation> weekViolations(String employeeId) => [
        for (final v in schedule.violations)
          if (v.employeeId == employeeId && v.day == null) v,
      ];

  /// Day-level violations not tied to one person (H12 pairs etc.).
  List<Violation> dayViolations(int day) => [
        for (final v in schedule.violations)
          if (v.day == day && (v.rule == 'H12' || v.rule == 'H13' || v.rule == 'H9')) v,
      ];

  int get legalCount => schedule.violations.where((v) => v.legal).length;
}

@riverpod
PlanView? planView(Ref ref) {
  final club = ref.watch(clubProvider).value;
  final s = ref.watch(currentScheduleProvider);
  if (club == null || s == null) return null;
  return PlanView(club, s, ref.watch(clockProvider), sickLeaves: ref.watch(sickLeavesProvider));
}

/// The published plan of the week, for employee screens.
@riverpod
PlanView? publishedView(Ref ref) {
  final club = ref.watch(clubProvider).value;
  final s = ref.watch(publishedScheduleProvider);
  if (club == null || s == null) return null;
  return PlanView(club, s, ref.watch(clockProvider), sickLeaves: ref.watch(sickLeavesProvider));
}
