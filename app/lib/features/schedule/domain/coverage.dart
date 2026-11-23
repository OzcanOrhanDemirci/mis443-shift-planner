/// Coverage read-out of a plan: who covers which slot, where demand is not
/// met, and where the owner steps in at the register. Mirrors the engine's
/// plan.decode() so the screens show the same numbers the engine scores.
library;

import '../../club/domain/club.dart';
import 'plan.dart';

/// Someone on the floor at a given moment.
class OnDuty {
  const OnDuty(this.employee, this.position, this.floor, this.shift, {this.owner = false});
  final Employee employee;
  final String position;
  final Floor floor;
  final Shift shift;
  final bool owner;
}

/// A position short of staff in a slot.
class Gap {
  const Gap(this.position, this.floor, this.missing, this.shift);
  final String position;
  final Floor floor;
  final int missing;
  final Shift shift;
}

class OwnerCashSpell {
  const OwnerCashSpell(this.day, this.shift, this.hours, this.absentCashiers);
  final int day;
  final Shift shift;
  final int hours;
  final List<Employee> absentCashiers;
}

class Coverage {
  Coverage(this.plan, this.config, List<Employee> employees)
      : employees = [for (final e in employees) if (!e.isOwner) e],
        owner = employees.where((e) => e.isOwner).firstOrNull {
    _decode();
  }

  final WeekPlan plan;
  final ClubConfig config;
  final List<Employee> employees;
  final Employee? owner;

  late final List<String> positions = config.positions.keys.toList();

  /// [day][position][slot]
  late final List<Map<String, List<int>>> cov;
  late final List<Map<String, List<int>>> understaffed;

  /// [day][slot] 1 when the owner backs up the register.
  late final List<List<int>> ownerCash;

  static bool covers(Assignment a, int slot) {
    if (a.shift == Shift.morning) return slot <= 7 + a.overtimeH;
    if (a.shift == Shift.evening) return slot >= 5 - a.overtimeH;
    return false;
  }

  /// Slot index for a minute of the day, or null outside 08:30-21:30.
  static int? slotOf(int minuteOfDay) {
    final t = (minuteOfDay - ClubConfig.firstSlotMinute) ~/ 60;
    if (minuteOfDay < ClubConfig.firstSlotMinute || t >= ClubConfig.slotCount) return null;
    return t;
  }

  void _decode() {
    cov = [];
    understaffed = [];
    ownerCash = [];
    for (var d = 0; d < 7; d++) {
      final day = plan.day(d);
      final c = {for (final p in positions) p: List.filled(ClubConfig.slotCount, 0)};
      for (final e in employees) {
        final a = plan.at(e.id, d);
        if (a == null || a.position == null || !a.shift.works) continue;
        for (var t = 0; t < ClubConfig.slotCount; t++) {
          if (covers(a, t)) c[a.position]![t]++;
        }
      }
      final oc = List.filled(ClubConfig.slotCount, 0);
      final u = <String, List<int>>{};
      for (final p in positions) {
        u[p] = List.generate(ClubConfig.slotCount, (t) {
          var gap = config.demandAt(day, p, t) - c[p]![t];
          if (gap < 0) gap = 0;
          if (p == 'CASH' && gap > 0) {
            oc[t] = 1;
            gap -= 1;
          }
          return gap;
        });
      }
      cov.add(c);
      understaffed.add(u);
      ownerCash.add(oc);
    }
  }

  /// People working at a slot of a day, with the owner when at the register.
  List<OnDuty> onDuty(int day, int slot) {
    final out = <OnDuty>[];
    for (final e in employees) {
      final a = plan.at(e.id, day);
      if (a == null || a.position == null || !covers(a, slot)) continue;
      out.add(OnDuty(e, a.position!, config.floorOf(a.position!, morning: a.shift == Shift.morning),
          a.shift));
    }
    if (owner != null && ownerCash[day][slot] == 1) {
      final morningCashier = out.any((o) => o.position == 'CASH' && o.shift == Shift.morning);
      final floor = (!morningCashier && slot <= 7) ? Floor.low : Floor.mid;
      out.add(OnDuty(owner!, 'CASH', floor, slot < 5 ? Shift.morning : Shift.evening, owner: true));
    }
    return out;
  }

  /// Positions short at a slot, labelled with the shift that is short.
  List<Gap> gaps(int day, int slot) {
    final out = <Gap>[];
    final date = plan.day(day);
    for (final p in positions) {
      final miss = understaffed[day][p]![slot];
      if (miss <= 0) continue;
      var shift = slot < 5 ? Shift.morning : Shift.evening;
      if (slot >= 5 && slot < 8) {
        final (s, _) = config.shiftDemand(date, p);
        final morningHere = employees.where((e) {
          final a = plan.at(e.id, day);
          return a != null && a.position == p && a.shift == Shift.morning && covers(a, slot);
        }).length;
        if (morningHere < s) shift = Shift.morning;
      }
      out.add(Gap(p, config.floorOf(p, morning: shift == Shift.morning), miss, shift));
    }
    return out;
  }

  /// Headcount on a shift of a day vs. the shift's total need.
  (int, int) shiftCount(int day, Shift shift) {
    final have = employees.where((e) => plan.at(e.id, day)?.shift == shift).length;
    final (s, a) = config.dayShiftNeed(plan.day(day));
    return (have, shift == Shift.morning ? s : a);
  }

  /// Total person-hours short over the week, and in the 13:30-16:30 block.
  (int, int) understaffedHours() {
    var all = 0, peak = 0;
    for (var d = 0; d < 7; d++) {
      for (final row in understaffed[d].values) {
        for (var t = 0; t < row.length; t++) {
          all += row[t];
          if (t >= 5 && t < 8) peak += row[t];
        }
      }
    }
    return (all, peak);
  }

  /// Shifts (day, morning/evening) with a staffing gap.
  int shortShifts() {
    var n = 0;
    for (var d = 0; d < 7; d++) {
      for (final s in [Shift.morning, Shift.evening]) {
        final (have, need) = shiftCount(d, s);
        if (have < need) n++;
      }
    }
    return n;
  }

  /// The owner's spells at the register, one per day and shift.
  List<OwnerCashSpell> ownerSpells() {
    final out = <OwnerCashSpell>[];
    final cashiers = employees.where((e) => e.positions.contains('CASH') && e.role == 'CASHIER');
    for (var d = 0; d < 7; d++) {
      final m = ownerCash[d].sublist(0, 5).fold(0, (s, v) => s + v);
      final pk = ownerCash[d].sublist(5, 8).fold(0, (s, v) => s + v);
      final e = ownerCash[d].sublist(8).fold(0, (s, v) => s + v);
      if (m + pk + e == 0) continue;
      final absent = [
        for (final c in cashiers)
          if (!(plan.at(c.id, d)?.shift.works ?? false)) c,
      ];
      final morning = m > 0 || (pk > 0 && e == 0);
      out.add(OwnerCashSpell(d, morning ? Shift.morning : Shift.evening, m + pk + e, absent));
    }
    return out;
  }

  /// Start of the night watch (21:30), as minutes of the day.
  static const nightStart = 21 * 60 + 30;

  /// Who is on the night shift of a day. When the club has a night
  /// watchman and he is off, the owner sleeps on site and is listed instead.
  List<OnDuty> nightCrew(int day) {
    final out = <OnDuty>[];
    for (final e in employees) {
      final a = plan.at(e.id, day);
      if (a == null || a.shift != Shift.night) continue;
      final pos = a.position ?? e.primary ?? (e.positions.isEmpty ? '' : e.positions.first);
      out.add(OnDuty(e, pos, config.positions[pos]?.floor ?? Floor.up, Shift.night));
    }
    final hasWatch = employees.any((e) => e.role == 'NIGHT_WATCH');
    if (owner != null && hasWatch && !out.any((o) => o.employee.role == 'NIGHT_WATCH')) {
      out.add(OnDuty(owner!, 'NIGHT', Floor.up, Shift.night, owner: true));
    }
    return out;
  }

  int floorCount(int day, int slot, Floor f) =>
      onDuty(day, slot).where((o) => o.floor == f).length;
}
