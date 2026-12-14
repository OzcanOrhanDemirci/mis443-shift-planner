import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/data/backend.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/util/format.dart';
import '../../../../core/widgets/hasir.dart';
import '../../../../core/widgets/hicons.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../club/domain/club.dart';
import '../../domain/plan.dart';
import '../plan_actions.dart';
import '../plan_view.dart';
import 'cell_editor.dart';
import 'shift_chip.dart';

enum RosterFilter { all, kitchen, floor, support }

String groupTitle(L10n l, StaffGroup g) => switch (g) {
      StaffGroup.kitchenBar => l.groupKitchenBar,
      StaffGroup.cashHost => l.groupCashHost,
      StaffGroup.floorPool => l.groupFloorPool,
      StaffGroup.support => l.groupSupport,
    };

bool _inFilter(RosterFilter f, StaffGroup g) => switch (f) {
      RosterFilter.all => true,
      RosterFilter.kitchen => g == StaffGroup.kitchenBar,
      RosterFilter.floor => g == StaffGroup.floorPool || g == StaffGroup.cashHost,
      RosterFilter.support => g == StaffGroup.support,
    };

/// Short role label next to a name (the concept says 'Havuz', 'Şef').
String staffRole(L10n l, ClubConfig cfg, Employee e) {
  if (e.tags.contains('chef')) return l.roleChef;
  return switch (e.role) {
    'POOL' => l.rolePool,
    'HR' => l.roleHr,
    'NIGHT_WATCH' => l.roleNightWatch,
    'SECURITY' => l.roleSecurity,
    _ => cfg.label(e.mainPosition),
  };
}

Map<StaffGroup, List<Employee>> groupStaff(Club club, {WeekPlan? plan}) {
  final out = {for (final g in StaffGroup.values) g: <Employee>[]};
  for (final e in club.planned) {
    if (plan != null && !plan.cells.containsKey(e.id)) continue;
    out[ClubConfig.groupOf(e)]!.add(e);
  }
  out.removeWhere((_, v) => v.isEmpty);
  return out;
}

final _filterProvider = NotifierProvider<_Filter, RosterFilter>(_Filter.new);

class _Filter extends Notifier<RosterFilter> {
  @override
  RosterFilter build() => RosterFilter.all;
  void set(RosterFilter f) => state = f;
}

final _labelModeProvider = NotifierProvider<_LabelMode, bool>(_LabelMode.new);

/// false: cells say Sabah/Akşam; true: cells name the position.
class _LabelMode extends Notifier<bool> {
  @override
  bool build() => false;
  void toggle() => state = !state;
}

String cellLabel(L10n l, ClubConfig cfg, Assignment a, bool positions, {bool sick = false}) {
  if (!positions || !a.shift.works || a.position == null) return shiftName(l, a.shift, sick: sick);
  return cfg.label(a.position);
}

String cellTooltip(L10n l, ClubConfig cfg, Assignment a, List<Violation> vs, {bool sick = false}) {
  final b = StringBuffer(shiftName(l, a.shift, sick: sick));
  if (a.shift == Shift.morning) b.write(' 08:30-16:30');
  if (a.shift == Shift.evening) b.write(' 13:30-21:30');
  if (a.shift.works && a.position != null) {
    b.write('\n${positionAndFloor(l, cfg, a.position!, morning: a.shift == Shift.morning)}');
  }
  if (a.overtimeH > 0) b.write('\n${l.overtimeHours(a.overtimeH)}');
  for (final v in vs) {
    b.write('\n${v.message}');
  }
  return b.toString();
}

Future<void> _edit(BuildContext context, WidgetRef ref, PlanView view, Employee e, int d) async {
  final a = view.plan.at(e.id, d);
  if (a == null) return;
  final next = await editCell(context, view.club, e, a, d, violations: view.violationsAt(e.id, d));
  if (next == null || next.sameAs(a)) return;
  await ref.read(planActionsProvider.notifier).edit(view.schedule, e.id, d, next);
}

/// Desktop roster: employee × day grid with hours and per-shift totals.
class RosterTable extends ConsumerWidget {
  const RosterTable({super.key, required this.view, required this.editable});
  final PlanView view;
  final bool editable;

  static const nameW = 214.0;
  static const hoursW = 78.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final filter = ref.watch(_filterProvider);
    final positions = ref.watch(_labelModeProvider);
    final cfg = view.club.config;
    final groups = groupStaff(view.club, plan: view.plan);
    final today = view.todayIndex;
    final busy = ref.watch(planActionsProvider).busy == PlanBusy.validating;
    final staffN = groups.values.fold<int>(0, (total, group) => total + group.length);

    Widget dayHead(int i) {
      final date = view.plan.day(i);
      final we = date.weekday >= 6;
      final special = cfg.specialDays[dateOnly(date)];
      final isToday = i == today;
      final inner = Column(mainAxisSize: MainAxisSize.min, children: [
        Text(upperTr(dayShort(l)[i]), style: Ht.mono(11, spacing: .14, color: isToday ? const Color(0xFFE9C27A) : Hc.muted)),
        const SizedBox(height: 2),
        Text('${date.day}', style: Ht.serif(30, weight: 420, height: 1.05, color: isToday ? Hc.cream : Hc.ink)),
        SizedBox(
          height: 13,
          // in a narrow column the word shrinks instead of losing a letter
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              upperTr(isToday ? l.today : special != null ? l.holiday : we ? l.weekend : ''),
              style: Ht.sans(10.5, weight: 700, spacing: .8, color: isToday ? const Color(0xFFE9C27A) : (special != null ? Hc.terra : Hc.muted)),
            ),
          ),
        ),
      ]);
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
          child: Center(
            child: isToday
                ? Container(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 7),
                    decoration: BoxDecoration(color: Hc.navyDeep, borderRadius: BorderRadius.circular(18)),
                    child: inner,
                  )
                : inner,
          ),
        ),
      );
    }

    final rows = <Widget>[];
    for (final g in groups.entries) {
      if (!_inFilter(filter, g.key)) continue;
      rows.add(GroupRule(groupTitle(l, g.key), l.peopleCount(g.value.length)));
      for (final e in g.value) {
        rows.add(_Row(view: view, e: e, editable: editable, positions: positions));
      }
    }

    Widget totals(Shift sh) => Container(
          height: 50,
          color: const Color(0xFFFBF6EE),
          child: Row(children: [
            SizedBox(
              width: nameW,
              child: Padding(
                padding: const EdgeInsets.only(left: 28),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '${shiftName(l, sh)} ', style: Ht.sans(14, weight: 700)),
                  TextSpan(text: l.peopleVsNeed, style: Ht.sans(14, color: Hc.muted)),
                ])),
              ),
            ),
            for (var d = 0; d < 7; d++)
              Expanded(
                child: Center(child: _CountPill(view.coverage.shiftCount(d, sh))),
              ),
            const SizedBox(width: hoursW),
          ]),
        );

    return PaperCard(
      clip: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 16),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: '${l.rosterTitleA} '),
                  TextSpan(text: l.rosterTitleB, style: Ht.serif(32, italic: true, weight: 350, color: Hc.muted)),
                ]), style: Ht.serif(32, weight: 450, height: 1, spacing: -.5)),
                const SizedBox(height: 8),
                Text(l.rosterSub(staffN), style: Ht.sans(13.5, color: Hc.muted)),
              ]),
            ),
            if (busy) ...[
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Hc.navy)),
              const SizedBox(width: 10),
              Text(l.validating, style: Ht.sans(13, color: Hc.muted)),
              const SizedBox(width: 16),
            ],
            SegPills<RosterFilter>(
              items: [
                (RosterFilter.all, l.filterAll),
                (RosterFilter.kitchen, l.filterKitchen),
                (RosterFilter.floor, l.filterFloor),
                (RosterFilter.support, l.filterSupport),
              ],
              value: filter,
              onChanged: (f) => ref.read(_filterProvider.notifier).set(f),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 18),
          // Legend on the left, the switch and the hint on the right; in a
          // window too narrow for both on one line the right group moves
          // under the legend.
          child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              LegendChip(shift: Shift.morning, text: '${l.shiftMorning} 08:30-16:30'),
              const SizedBox(width: 8),
              LegendChip(shift: Shift.evening, text: '${l.shiftEvening} 13:30-21:30'),
              const SizedBox(width: 8),
              LegendChip(shift: Shift.off, text: l.cellOffDay),
              const SizedBox(width: 8),
              LegendChip(shift: Shift.leave, text: l.legendLeave),
            ]),
            Row(mainAxisSize: MainAxisSize.min, children: [
            Tap(
              onTap: () => ref.read(_labelModeProvider.notifier).toggle(),
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: positions ? Hc.navyDeep : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: positions ? Hc.navyDeep : Hc.line),
                ),
                alignment: Alignment.center,
                child: Text(l.showPositions, style: Ht.sans(12.5, weight: 600, color: positions ? Hc.cream : Hc.ink2)),
              ),
            ),
            const SizedBox(width: 14),
            Text('★ ', style: Ht.sans(13, color: Hc.sun)),
            Text(l.rosterHint, style: Ht.sans(12.5, color: Hc.muted)),
            ]),
          ]),
        ),
        Container(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: Hc.line2), bottom: BorderSide(color: Hc.line)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            SizedBox(
              width: nameW,
              child: Padding(
                padding: const EdgeInsets.only(left: 28, bottom: 12),
                child: Text(upperTr(l.team), style: Ht.mono(11, spacing: .14)),
              ),
            ),
            for (var i = 0; i < 7; i++) dayHead(i),
            SizedBox(
              width: hoursW,
              child: Padding(
                padding: const EdgeInsets.only(right: 28, bottom: 12),
                child: Text(upperTr(l.hoursCol), textAlign: TextAlign.right, style: Ht.mono(11, spacing: .14)),
              ),
            ),
          ]),
        ),
        ...rows,
        const SizedBox(height: 2),
        totals(Shift.morning),
        totals(Shift.evening),
        const SizedBox(height: 12),
      ]),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill(this.v);
  final (int, int) v;
  @override
  Widget build(BuildContext context) {
    final (have, need) = v;
    final ok = have >= need;
    return Container(
      constraints: const BoxConstraints(minWidth: 60),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: ok ? Hc.okTint : Hc.terraTint, borderRadius: BorderRadius.circular(13)),
      child: Text('$have / $need', textAlign: TextAlign.center, style: Ht.sans(13.5, weight: 700, color: ok ? Hc.ok : Hc.terraInk)),
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row({required this.view, required this.e, required this.editable, required this.positions});
  final PlanView view;
  final Employee e;
  final bool editable;
  final bool positions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final cfg = view.club.config;
    final today = view.todayIndex;
    final hoursV = view.plan.weeklyHours(e.id);
    final weekV = view.weekViolations(e.id);
    final over = hoursV > 45;
    return Container(
      height: 44,
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
      child: Row(children: [
        SizedBox(
          width: RosterTable.nameW,
          child: Padding(
            padding: const EdgeInsets.only(left: 28, right: 8),
            child: Row(children: [
              Initial(e.initial),
              const SizedBox(width: 11),
              Text(e.name, style: Ht.sans(15, weight: 620)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(staffRole(l, cfg, e),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: Ht.sans(12.5, color: Hc.muted)),
              ),
              if (e.isKey) Padding(padding: const EdgeInsets.only(left: 6), child: Tooltip(message: l.keyPerson, child: Text('★', style: Ht.sans(13, color: Hc.sun)))),
              if (e.isNewcomer)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: Hc.terraTint, borderRadius: BorderRadius.circular(6)),
                  child: Text(upperTr(l.newcomer), style: Ht.sans(10, weight: 750, spacing: .8, color: Hc.terra)),
                ),
            ]),
          ),
        ),
        for (var d = 0; d < 7; d++)
          Expanded(
            child: _Cell(
              view: view,
              e: e,
              d: d,
              today: d == today,
              weekend: d >= 5,
              editable: editable,
              positions: positions,
              onEdit: () => _edit(context, ref, view, e, d),
            ),
          ),
        SizedBox(
          width: RosterTable.hoursW,
          child: Tooltip(
            message: [
              l.weekHoursTip(hours(hoursV)),
              for (final v in weekV) v.message,
            ].join('\n'),
            child: Padding(
              padding: const EdgeInsets.only(right: 28, left: 4),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(hours(hoursV),
                    style: Ht.sans(15, weight: 700, color: weekV.isNotEmpty || over ? Hc.terra : Hc.ink)),
                const SizedBox(height: 5),
                _HoursBar(hours: hoursV, flagged: weekV.isNotEmpty),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

class _HoursBar extends StatelessWidget {
  const _HoursBar({required this.hours, this.flagged = false});
  final double hours;
  final bool flagged;
  static const width = 44.0;
  @override
  Widget build(BuildContext context) {
    // The bar keeps its width; above 45 h the overtime takes a terracotta
    // share of it.
    final over = hours > 45;
    final base = over ? width * 45 / hours - 2 : (hours.clamp(0, 45) / 45) * width;
    final extra = over ? width - base - 2 : 0.0;
    return SizedBox(
      width: width,
      height: 4,
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        Container(
          width: base,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: LinearGradient(colors: flagged ? [Hc.terra, Hc.terra] : const [Hc.navy, Hc.sea]),
          ),
        ),
        if (hours > 45) ...[
          const SizedBox(width: 2),
          Container(width: extra, decoration: BoxDecoration(color: Hc.terra, borderRadius: BorderRadius.circular(2))),
        ],
      ]),
    );
  }
}

class _Cell extends StatefulWidget {
  const _Cell({
    required this.view,
    required this.e,
    required this.d,
    required this.today,
    required this.weekend,
    required this.editable,
    required this.positions,
    required this.onEdit,
  });
  final PlanView view;
  final Employee e;
  final int d;
  final bool today;
  final bool weekend;
  final bool editable;
  final bool positions;
  final VoidCallback onEdit;

  @override
  State<_Cell> createState() => _CellState();
}

class _CellState extends State<_Cell> {
  var _hover = false;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final v = widget.view;
    final a = v.plan.at(widget.e.id, widget.d);
    if (a == null) return const SizedBox.shrink();
    final vs = v.violationsAt(widget.e.id, widget.d);
    final cfg = v.club.config;
    Widget chip = ShiftChip(
      shift: a.shift,
      label: cellLabel(l, cfg, a, widget.positions, sick: v.sickAt(widget.e.id, widget.d)),
      flagged: vs.isNotEmpty,
      overtime: a.overtimeH,
      fontSize: widget.positions ? 12 : 13,
    );
    chip = AnimatedScale(duration: const Duration(milliseconds: 120), scale: _hover && widget.editable ? 1.04 : 1, child: chip);
    return Tooltip(
      message: cellTooltip(l, cfg, a, vs, sick: v.sickAt(widget.e.id, widget.d)),
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: widget.editable ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.editable ? widget.onEdit : null,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
            decoration: BoxDecoration(
              gradient: widget.today
                  ? const LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x1AE3A72B), Color(0x0AE3A72B)])
                  : null,
              color: widget.today ? null : (widget.weekend ? const Color(0x38EADBC2) : null),
            ),
            child: chip,
          ),
        ),
      ),
    );
  }
}

/// Phone roster: one day at a time with a day strip.
class PhoneDayRoster extends ConsumerStatefulWidget {
  const PhoneDayRoster({super.key, required this.view, required this.editable});
  final PlanView view;
  final bool editable;
  @override
  ConsumerState<PhoneDayRoster> createState() => _PhoneDayRosterState();
}

class _PhoneDayRosterState extends ConsumerState<PhoneDayRoster> {
  late int day = widget.view.todayIndex ?? widget.view.focus.$1;

  /// Groups the user opened or closed on the phone. A group starts closed,
  /// so the first look is the day and one line per group; one with a flagged
  /// cell that day starts open.
  final Set<StaffGroup> _open = {};
  final Set<StaffGroup> _closed = {};

  bool _isOpen(StaffGroup g, List<Employee> staff) {
    if (_open.contains(g)) return true;
    if (_closed.contains(g)) return false;
    return staff.any((e) => widget.view.violationsAt(e.id, day).isNotEmpty);
  }

  void _toggle(StaffGroup g, bool open) => setState(() {
        (open ? _open : _closed).remove(g);
        (open ? _closed : _open).add(g);
      });

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final v = widget.view;
    final cfg = v.club.config;
    final groups = groupStaff(v.club, plan: v.plan);
    final (mh, mn) = v.coverage.shiftCount(day, Shift.morning);
    final (eh, en) = v.coverage.shiftCount(day, Shift.evening);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: 78,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: 7,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final date = v.plan.day(i);
            final on = i == day;
            final today = i == v.todayIndex;
            return Tap(
              onTap: () => setState(() => day = i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 50,
                decoration: BoxDecoration(
                  color: on ? Hc.navyDeep : Hc.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: on ? Hc.navyDeep : (today ? Hc.sun : const Color(0x1214212F)), width: today && !on ? 1.6 : 1),
                ),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(upperTr(dayShort(l)[i]), style: Ht.mono(10, spacing: .12, color: on ? const Color(0xFFE9C27A) : Hc.muted)),
                  const SizedBox(height: 2),
                  Text('${date.day}', style: Ht.serif(24, weight: 420, height: 1.05, color: on ? Hc.cream : Hc.ink)),
                  if (v.dayViolations(i).isNotEmpty || v.schedule.violations.any((x) => x.day == i))
                    Container(margin: const EdgeInsets.only(top: 3), width: 5, height: 5, decoration: const BoxDecoration(color: Hc.terra, shape: BoxShape.circle)),
                ]),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: PaperCard(
          clip: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '${dayLong(l)[day]} '),
                    TextSpan(text: '${v.plan.day(day).day} ${monthName(context, v.plan.day(day))}',
                        style: Ht.serif(24, italic: true, weight: 350, color: Hc.muted)),
                  ]), style: Ht.serif(24, weight: 460, height: 1.1)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
              child: Row(children: [
                Text('${l.shiftMorning} ', style: Ht.sans(13, weight: 700)),
                _CountPill((mh, mn)),
                const SizedBox(width: 12),
                Text('${l.shiftEvening} ', style: Ht.sans(13, weight: 700)),
                _CountPill((eh, en)),
              ]),
            ),
            for (final g in groups.entries) ...[
              _GroupToggle(
                title: groupTitle(l, g.key),
                note: l.peopleCount(g.value.length),
                morning: g.value.where((e) => v.plan.at(e.id, day)?.shift == Shift.morning).length,
                later: g.value.where((e) => const {Shift.evening, Shift.night}.contains(v.plan.at(e.id, day)?.shift)).length,
                open: _isOpen(g.key, g.value),
                onTap: () => _toggle(g.key, _isOpen(g.key, g.value)),
              ),
              if (_isOpen(g.key, g.value))
                for (final e in g.value)
                Builder(builder: (context) {
                  final a = v.plan.at(e.id, day)!;
                  final vs = v.violationsAt(e.id, day);
                  return Tap(
                    onTap: widget.editable ? () => _edit(context, ref, v, e, day) : null,
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
                      child: Row(children: [
                        Initial(e.initial, size: 30),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Text(e.name, style: Ht.sans(14.5, weight: 620)),
                              if (e.isKey) Text(' ★', style: Ht.sans(12, color: Hc.sun)),
                            ]),
                            Text(
                              a.shift.works && a.position != null
                                  ? positionAndFloor(l, cfg, a.position!, morning: a.shift == Shift.morning)
                                  : staffRole(l, cfg, e),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Ht.sans(12, color: Hc.muted),
                            ),
                          ]),
                        ),
                        SizedBox(
                          width: 104,
                          child: ShiftChip(
                              shift: a.shift,
                              label: shiftName(l, a.shift, sick: v.sickAt(e.id, day)),
                              flagged: vs.isNotEmpty,
                              overtime: a.overtimeH,
                              height: 30,
                              fontSize: 12.5),
                        ),
                        SizedBox(
                          width: 34,
                          child: Text(hours(v.plan.weeklyHours(e.id)),
                              textAlign: TextAlign.right,
                              style: Ht.sans(13.5, weight: 700, color: v.plan.weeklyHours(e.id) > 45 ? Hc.terra : Hc.ink)),
                        ),
                      ]),
                    ),
                  );
                }),
            ],
            const SizedBox(height: 8),
          ]),
        ),
      ),
    ]);
  }
}

/// A staff group's heading on the phone's day card; it opens and closes the
/// group's list. Closed, it still says how many of the group work the
/// morning and the evening that day.
class _GroupToggle extends StatelessWidget {
  const _GroupToggle({
    required this.title,
    required this.note,
    required this.morning,
    required this.later,
    required this.open,
    required this.onTap,
  });
  final String title;
  final String note;
  final int morning;
  final int later;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget count(HIcon icon, int n) => Row(mainAxisSize: MainAxisSize.min, children: [
          HIconView(icon, size: 14, color: Hc.muted, stroke: 1.8),
          const SizedBox(width: 3),
          Text('$n', style: Ht.sans(12.5, weight: 650, color: Hc.ink2)),
        ]);
    return Tap(
      onTap: onTap,
      child: Container(
        height: 56,
        margin: const EdgeInsets.only(top: 4),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: open ? Hc.line : Hc.line2))),
        child: Row(children: [
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(upperOf(context, title),
                    maxLines: 1, style: Ht.mono(11, weight: 600, spacing: .16, color: Hc.ink2)),
              ),
              const SizedBox(height: 3),
              Text(note, style: Ht.sans(12.5, color: Hc.muted)),
            ]),
          ),
          const SizedBox(width: 12),
          count(HIcon.sun, morning),
          const SizedBox(width: 10),
          count(HIcon.moon, later),
          const SizedBox(width: 10),
          AnimatedRotation(
            turns: open ? .25 : 0,
            duration: const Duration(milliseconds: 180),
            child: const HIconView(HIcon.chevronRight, size: 16, color: Hc.ink2, stroke: 2),
          ),
        ]),
      ),
    );
  }
}
