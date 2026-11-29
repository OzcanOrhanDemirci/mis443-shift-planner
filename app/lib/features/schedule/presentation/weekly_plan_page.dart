import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../app/shell.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/diorama.dart';
import '../../../core/widgets/hasir.dart';
import '../../../core/widgets/hicons.dart';
import '../../../l10n/app_localizations.dart';
import '../../club/domain/club.dart';
import '../domain/plan.dart';
import 'plan_actions.dart';
import 'plan_view.dart';
import 'widgets/plan_side.dart';
import 'widgets/roster.dart';

/// Screen 2: the week's plan. Desktop is the concept's hero page
/// (design/site/web.html); the phone shows the same week one day at a time.
class WeeklyPlanPage extends ConsumerWidget {
  const WeeklyPlanPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = isWide(context);
    final view = ref.watch(planViewProvider);
    final s = ref.watch(authProvider);
    final week = ref.watch(activeWeekProvider);
    final loading = ref.watch(schedulesProvider).isLoading || ref.watch(clubProvider).isLoading;
    ref.listen(planActionsProvider, (_, next) {
      final l = L10n.of(context);
      final blockedBy = next.publishBlockedBy;
      final msg = blockedBy != null
          ? '${l.publishBlocked}\n${blockedBy.message}'
          : next.error ?? switch (next.notice) {
              'solved' => l.solvedNotice,
              'published' => l.publishedNotice,
              _ => null,
            };
      if (msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(msg, style: Ht.sans(14, weight: 550, color: Hc.cream)),
          backgroundColor: next.error != null || blockedBy != null ? Hc.terraInk : Hc.navyDeep,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          width: wide ? 460 : null,
        ));
        ref.read(planActionsProvider.notifier).clear();
      }
    });

    final children = <Widget>[];
    final Widget hero;
    if (view == null) {
      hero = loading
          ? const HeroMessage()
          : _EmptyWeek(week: week ?? mondayOf(ref.watch(clockProvider)), manager: s?.isManager ?? false);
    } else if (wide) {
      hero = _DesktopHero(view: view);
      children.addAll([
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: RosterTable(view: view, editable: s?.isManager ?? false)),
          const SizedBox(width: 28),
          SizedBox(width: 372, child: PlanSide(view: view)),
        ]),
      ]);
    } else {
      hero = _PhoneHero(view: view);
      children.addAll([
        PhoneDayRoster(view: view, editable: s?.isManager ?? false),
        const SizedBox(height: 18),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: PlanSide(view: view, compact: true)),
      ]);
    }
    return PageFrame(location: '/plan', hero: hero, children: children);
  }
}

/// Hero numbers and sentences computed from the schedule.
class _HeroFacts {
  _HeroFacts(BuildContext context, PlanView v) {
    final l = L10n.of(context);
    final cov = v.coverage;
    final staff = v.club.planned.where((e) => v.plan.cells.containsKey(e.id));
    violations = v.schedule.violations.length;
    final hours = [for (final e in staff) v.plan.weeklyHours(e.id)];
    final counts = <double, int>{};
    for (final h in hours) {
      counts[h] = (counts[h] ?? 0) + 1;
    }
    modeHours = counts.entries.isEmpty ? 0 : (counts.entries.toList()..sort((a, b) => b.value - a.value)).first.key;
    over = hours.where((h) => h > 45).length;
    allSame = counts.length == 1;
    final short = <(int, Shift)>[];
    for (var d = 0; d < 7; d++) {
      for (final sh in [Shift.morning, Shift.evening]) {
        final (have, need) = cov.shiftCount(d, sh);
        if (have < need) short.add((d, sh));
      }
    }
    shortShifts = short.length;
    final days = dayShort(l);
    String where(List<(int, Shift)> xs) {
      if (xs.isEmpty) return '';
      final weekdayEvenings = xs.where((x) => x.$1 < 5 && x.$2 == Shift.evening).length;
      if (weekdayEvenings == xs.length && xs.length >= 4) return l.weekdayEvenings;
      return xs.take(3).map((x) => '${days[x.$1]} ${x.$2 == Shift.morning ? l.morningLower : l.eveningLower}').join(', ') +
          (xs.length > 3 ? '…' : '');
    }

    shortWhere = where(short);
    spells = cov.ownerSpells();
    ownerWhere = spells
        .take(3)
        .map((s) => '${dayLong(l)[s.day]} ${s.shift == Shift.morning ? l.morningLower : l.eveningLower}')
        .join(', ');
    staffCount = hours.length;
  }

  late final int violations;
  late final double modeHours;
  late final int over;
  late final bool allSame;
  late final int shortShifts;
  late final String shortWhere;
  late final List spells;
  late final String ownerWhere;
  late final int staffCount;

  String lead(L10n l) => violations == 0 ? l.leadClean : l.leadViolations(violations);
  String rest(L10n l) {
    final parts = <String>[];
    if (shortShifts > 0) parts.add(l.leadShort(shortShifts, shortWhere));
    if (spells.isNotEmpty) parts.add(l.leadOwner(spells.length));
    if (parts.isEmpty) return l.leadAllCovered;
    return '${parts.join('; ')}.';
  }
}

class _WeekKicker extends ConsumerWidget {
  const _WeekKicker({required this.view, this.size = 12, this.rule = 44});
  final PlanView view;
  final double size;
  final double rule;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final ws = view.plan.weekStart;
    final cfg = view.club.config;
    final mid = ws.add(const Duration(days: 3));
    final phase = !cfg.inSeason(mid)
        ? l.offSeason
        : cfg.isPeak(mid)
            ? l.peakSeason
            : l.inSeason;
    return Kicker([l.weekNo(isoWeek(ws)), phase, '${ws.year}'], size: size, rule: rule);
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.view});
  final PlanView view;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final pub = view.schedule.published;
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: pub ? Hc.okTint : Hc.sunTint,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: pub ? Hc.ok : Hc.gold, shape: BoxShape.circle)),
        const SizedBox(width: 7),
        Text(
          upperOf(context, '${pub ? l.statusPublished : l.statusDraft} · v${view.schedule.version}'),
          style: Ht.mono(11, weight: 600, spacing: .1, color: pub ? Hc.ok : Hc.sunInk),
        ),
      ]),
    );
  }
}

class _WeekArrows extends ConsumerWidget {
  const _WeekArrows({required this.week});
  final DateTime week;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final weeks = ref.watch(planWeeksProvider);
    final manager = ref.watch(authProvider)?.isManager ?? false;
    final first = weeks.isEmpty ? week : weeks.first;
    final last = weeks.isEmpty ? week : weeks.last;
    // A manager may open any week to plan it; staff move between plans.
    final canBack = manager || week.isAfter(first);
    final canFwd = manager || week.isBefore(last);
    void go(int dir) => ref.read(selectedWeekProvider.notifier).set(week.add(Duration(days: 7 * dir)));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Opacity(opacity: canBack ? 1 : .35, child: RoundIconButton(HIcon.chevronLeft, size: 34, tooltip: l.prevWeek, onTap: canBack ? () => go(-1) : null)),
      const SizedBox(width: 6),
      Opacity(opacity: canFwd ? 1 : .35, child: RoundIconButton(HIcon.chevronRight, size: 34, tooltip: l.nextWeek, onTap: canFwd ? () => go(1) : null)),
    ]);
  }
}

class _Ctas extends ConsumerWidget {
  const _Ctas({required this.view, this.height = 52});
  final PlanView view;
  final double height;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final st = ref.watch(planActionsProvider);
    final act = ref.read(planActionsProvider.notifier);
    final manager = ref.watch(authProvider)?.isManager ?? false;
    if (!manager) return const SizedBox.shrink();
    final s = view.schedule;
    final rebuild = GhostPill(
      label: l.rebuildPlan,
      icon: HIcon.refresh,
      height: height,
      busy: st.busy == PlanBusy.solving,
      onPressed: st.busy == PlanBusy.none ? () => act.solve(s.weekStart) : null,
    );
    return Wrap(spacing: 10, runSpacing: 10, children: [
      if (!s.published)
        PrimaryPill(
          label: l.publishToTeam,
          height: height,
          busy: st.busy == PlanBusy.publishing,
          onPressed: st.busy == PlanBusy.none ? () => act.publish(s) : null,
        )
      else if (isWide(context))
        Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: height * .44),
          decoration: BoxDecoration(color: Hc.okTint, borderRadius: BorderRadius.circular(height)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            HIconView(HIcon.check, size: height * .33, color: Hc.ok, stroke: 2.4),
            SizedBox(width: height * .18),
            Text(l.publishedToTeam, style: Ht.sans(height * .3, weight: 650, color: Hc.ok)),
          ]),
        ),
      rebuild,
    ]);
  }
}

class _DesktopHero extends ConsumerWidget {
  const _DesktopHero({required this.view});
  final PlanView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final f = _HeroFacts(context, view);
    final ws = view.plan.weekStart;
    final we = ws.add(const Duration(days: 6));
    final sameMonth = ws.month == we.month;
    return Padding(
      padding: const EdgeInsets.only(top: 44),
      child: _DesktopPlanSplit(
        scene: _Arch(view: view),
        summary: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _WeekKicker(view: view),
            const SizedBox(width: 16),
            _WeekArrows(week: ws),
          ]),
          const SizedBox(height: 22),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${ws.day}'),
              TextSpan(text: '–', style: Ht.serif(118, weight: 300, color: Hc.muted, height: .9, spacing: -4.1)),
              TextSpan(text: '${we.day}\n'),
              TextSpan(
                text: sameMonth ? monthName(context, ws) : '${monthName(context, ws)}–${monthName(context, we)}',
                style: Ht.serif(sameMonth ? 118 : 84, weight: 340, italic: true, color: Hc.navy, height: .9, spacing: -4.1),
              ),
            ]),
            style: Ht.serif(118, weight: 380, height: .9, spacing: -4.1),
          ),
          const SizedBox(height: 26),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${f.lead(l)} ', style: Ht.sans(19, weight: 650, height: 1.5)),
                TextSpan(text: f.rest(l)),
              ]),
              style: Ht.sans(19, color: Hc.ink2, height: 1.5),
            ),
          ),
          const SizedBox(height: 24),
          Row(children: [_StatusBadge(view: view)]),
          const SizedBox(height: 18),
          _Ctas(view: view),
          const SizedBox(height: 46),
          _Stats(facts: f),
        ]),
      ),
    );
  }
}

class _DesktopPlanSplit extends StatelessWidget {
  const _DesktopPlanSplit({required this.summary, required this.scene});

  final Widget summary;
  final Widget scene;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 36.0;
        const sceneWidth = 660.0;
        final width = math.min(sceneWidth, (box.maxWidth - gap) / 2);
        return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: summary),
          const SizedBox(width: gap),
          SizedBox(
            width: width,
            child: FittedBox(child: SizedBox(width: sceneWidth, height: 640, child: scene)),
          ),
        ]);
      });
}

class _Stats extends StatelessWidget {
  const _Stats({required this.facts, this.compact = false});
  final _HeroFacts facts;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final f = facts;
    final items = [
      (
        '${f.violations}',
        f.violations == 0 ? Hc.ok : Hc.terra,
        l.statViolations,
        f.violations == 0 ? l.statViolationsNone : l.statViolationsSome
      ),
      (
        hours(f.modeHours),
        Hc.navy,
        f.allSame ? l.statHoursAll : l.statHoursMost,
        f.over == 0 ? l.statHoursNoOt(f.staffCount) : l.statHoursOt(f.over)
      ),
      ('${f.shortShifts}', Hc.terra, l.statShort, f.shortShifts == 0 ? l.statShortNone : f.shortWhere),
      ('${f.spells.length}', Hc.gold, l.statOwner, f.spells.isEmpty ? l.statOwnerNone : f.ownerWhere),
    ];
    Widget cell(int i) {
      final it = items[i];
      return Container(
        padding: EdgeInsets.fromLTRB(i == 0 || (compact && i == 2) ? 0 : (compact ? 16 : 22), compact ? 16 : 20, compact ? 10 : 22, 4),
        decoration: BoxDecoration(
          border: Border(
            left: (i == 0 || (compact && i == 2))
                ? BorderSide.none
                : const BorderSide(color: Color(0x1A14212F)),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(it.$1, style: Ht.serif(compact ? 44 : 54, weight: 420, color: it.$2, height: 1, spacing: -1)),
          SizedBox(height: compact ? 8 : 10),
          Text(it.$3, style: Ht.sans(compact ? 13.5 : 14.5, weight: 650)),
          const SizedBox(height: 3),
          Text(
            it.$4,
            maxLines: compact ? 2 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: Ht.sans(13, color: Hc.muted, height: 1.3),
          ),
        ]),
      );
    }

    final top = Container(height: 1, color: const Color(0x2414212F));
    if (compact) {
      return Column(children: [
        top,
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: cell(0)), Expanded(child: cell(1))])),
        const SizedBox(height: 10),
        Container(height: 1, color: const Color(0x1414212F)),
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(child: cell(2)), Expanded(child: cell(3))])),
      ]);
    }
    return Column(children: [
      top,
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < 4; i++) Expanded(child: cell(i))]),
      ),
    ]);
  }
}

/// The wicker arch with the club model and live floor counts.
class _Arch extends StatelessWidget {
  const _Arch({required this.view});
  final PlanView view;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final (day, minute) = view.focus;
    final slot = clampSlot(minute);
    final onDuty = view.coverage.onDuty(day, slot);
    int n(Floor f) => onDuty.where((o) => o.floor == f).length;
    final caption = view.live ? l.onFloorNow : l.onFloorSample;
    return Stack(clipBehavior: Clip.none, children: [
      const Positioned.fill(child: WickerArch()),
      Positioned(
        left: 0,
        right: 0,
        top: 44,
        child: Column(children: [
          Text(upperTr('$caption · ${dayLong(l)[day]} ${hmMinutes(minute)}'),
              style: Ht.mono(11.5, spacing: .2, color: const Color(0xE6FFF8EC))),
          const SizedBox(height: 6),
          Text(l.peopleOnFloors(onDuty.where((o) => !o.owner).length),
              style: Ht.serif(30, weight: 380, italic: true, color: const Color(0xFFFFF8EC)).copyWith(
                shadows: const [Shadow(color: Color(0x73281400), blurRadius: 14, offset: Offset(0, 2))],
              )),
        ]),
      ),
      Positioned.fill(
        child: DioramaScene(
          image: 'assets/img/diorama-web.png',
          anchors: 'assets/img/diorama-web.json',
          naturalWidth: 1600,
          imageLeft: -18,
          imageWidth: 700,
          imageBottom: -112,
          tags: [
            FloorTag('up', l.floorUp, n(Floor.up), const Offset(96, -6)),
            FloorTag('mid', l.floorMid, n(Floor.mid), const Offset(64, -40)),
            FloorTag('low', l.floorLow, n(Floor.low), const Offset(14, 52)),
          ],
        ),
      ),
      Positioned(
        right: 26,
        bottom: 24,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(color: const Color(0xB814212F), borderRadius: BorderRadius.circular(999)),
          child: Row(children: [
            DotLabel(Hc.sun, l.morningLower, textColor: const Color(0xFFF5EFE4)),
            const SizedBox(width: 12),
            DotLabel(const Color(0xFF2B5F8E), l.eveningLower, textColor: const Color(0xFFF5EFE4)),
            const SizedBox(width: 12),
            DotLabel(const Color(0xFFC2602A), l.ownerLower, textColor: const Color(0xFFF5EFE4)),
          ]),
        ),
      ),
    ]);
  }
}

int clampSlot(int minute) {
  final t = (minute - ClubConfig.firstSlotMinute) ~/ 60;
  return t.clamp(0, ClubConfig.slotCount - 1);
}

class _PhoneHero extends ConsumerWidget {
  const _PhoneHero({required this.view});
  final PlanView view;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final f = _HeroFacts(context, view);
    final ws = view.plan.weekStart;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: FittedBox(alignment: Alignment.centerLeft, fit: BoxFit.scaleDown, child: _WeekKicker(view: view, size: 11, rule: 18))),
          const SizedBox(width: 12),
          _WeekArrows(week: ws),
        ]),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(children: phoneWeekTitle(context, ws)),
          style: Ht.serif(52, weight: 380, height: .95, spacing: -1.6),
        ),
        const SizedBox(height: 14),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: '${f.lead(l)} ', style: Ht.sans(15.5, weight: 650, height: 1.45)),
            TextSpan(text: f.rest(l)),
          ]),
          style: Ht.sans(15.5, color: Hc.ink2, height: 1.45),
        ),
        const SizedBox(height: 14),
        _StatusBadge(view: view),
        const SizedBox(height: 14),
        _Ctas(view: view, height: 46),
        const SizedBox(height: 22),
        _Stats(facts: f, compact: true),
      ]),
    );
  }
}

class _EmptyWeek extends ConsumerWidget {
  const _EmptyWeek({required this.week, required this.manager});
  final DateTime week;
  final bool manager;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final st = ref.watch(planActionsProvider);
    final club = ref.watch(clubProvider).value;
    final wide = isWide(context);
    final we = week.add(const Duration(days: 6));
    final offSeason = club != null && !club.config.inSeason(week.add(const Duration(days: 3)));
    final needsTeam = manager && (club?.needsTeamSetup ?? false);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Kicker([l.weekNo(isoWeek(week)), if (offSeason) l.offSeason, '${week.year}'], size: wide ? 12 : 11, rule: wide ? 44 : 18),
        const SizedBox(width: 16),
        _WeekArrows(week: week),
      ]),
      SizedBox(height: wide ? 22 : 10),
      Text.rich(
        TextSpan(children: [
          if (!wide)
            ...phoneWeekTitle(context, week)
          else ...[
            TextSpan(text: '${week.day}'),
            TextSpan(text: '–', style: Ht.serif(118, weight: 300, color: Hc.muted)),
            TextSpan(text: '${we.day}\n'),
            TextSpan(
              text: week.month == we.month ? monthName(context, we) : '${monthName(context, week)}–${monthName(context, we)}',
              style: Ht.serif(week.month == we.month ? 118 : 84, weight: 340, italic: true, color: Hc.navy, spacing: -4.1),
            ),
          ],
        ]),
        style: Ht.serif(wide ? 118 : 52, weight: 380, height: .9, spacing: wide ? -4.1 : -1.6),
      ),
      SizedBox(height: wide ? 26 : 14),
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: '${manager ? l.emptyWeekTitle : l.emptyWeekEmployee}. ', style: Ht.sans(wide ? 19 : 15.5, weight: 650, height: 1.5)),
            TextSpan(text: needsTeam ? l.emptyWeekNeedsTeam : (manager ? l.emptyWeekBody : l.emptyWeekEmployeeBody)),
          ]),
          style: Ht.sans(wide ? 19 : 15.5, color: Hc.ink2, height: 1.5),
        ),
      ),
      SizedBox(height: wide ? 30 : 18),
      Wrap(spacing: 10, runSpacing: 10, children: [
        if (needsTeam)
          PrimaryPill(
            label: l.setUpTeam,
            height: wide ? 52 : 46,
            onPressed: () => context.go('/ayarlar'),
          )
        else if (manager)
          PrimaryPill(
            label: l.buildPlan,
            height: wide ? 52 : 46,
            busy: st.busy == PlanBusy.solving,
            onPressed: () => ref.read(planActionsProvider.notifier).solve(week),
          ),
        if (manager && offSeason)
          GhostPill(
            label: l.jumpToSeason,
            icon: HIcon.calendar,
            height: wide ? 52 : 46,
            onPressed: () => ref.read(selectedWeekProvider.notifier).set(seasonSampleWeek(club.config)),
          ),
      ]),
    ]);
    if (!wide) return Padding(padding: const EdgeInsets.fromLTRB(20, 18, 20, 6), child: text);
    return Padding(
      padding: const EdgeInsets.only(top: 44),
      child: _DesktopPlanSplit(
        summary: text,
        scene: const Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: WickerArch()),
          Positioned.fill(
            child: DioramaScene(
              image: 'assets/img/diorama-web.png',
              anchors: 'assets/img/diorama-web.json',
              naturalWidth: 1600,
              imageLeft: -18,
              imageWidth: 700,
              imageBottom: -112,
              tags: [],
            ),
          ),
        ]),
      ),
    );
  }
}
/// A peak-season week to plan when today is outside the season: the week
/// that holds the middle of the first peak month.
DateTime seasonSampleWeek(ClubConfig c) {
  final month = c.peakMonths.isEmpty ? c.seasonStart.month + 1 : c.peakMonths.first;
  return mondayOf(DateTime(c.seasonStart.year, month, 22));
}
/// The phone's week title: "20–26 Temmuz", and for a week that crosses a
/// month "27 Tem–2 Ağu", each day with its own month.
List<InlineSpan> phoneWeekTitle(BuildContext context, DateTime ws) {
  final we = ws.add(const Duration(days: 6));
  final month = Ht.serif(52, weight: 340, italic: true, color: Hc.navy, spacing: -1.6);
  final dash = TextSpan(text: '–', style: Ht.serif(52, weight: 300, color: Hc.muted));
  if (ws.month == we.month) {
    return [TextSpan(text: '${ws.day}'), dash, TextSpan(text: '${we.day} '), TextSpan(text: monthName(context, ws), style: month)];
  }
  String short(DateTime d) => DateFormat.MMM(localeOf(context)).format(d);
  return [
    TextSpan(text: '${ws.day} '),
    TextSpan(text: short(ws), style: month),
    dash,
    TextSpan(text: '${we.day} '),
    TextSpan(text: short(we), style: month),
  ];
}
