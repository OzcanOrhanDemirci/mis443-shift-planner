import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell.dart';
import '../../../core/data/backend.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/hasir.dart';
import '../../../l10n/app_localizations.dart';
import '../../club/domain/club.dart';
import '../../schedule/presentation/plan_view.dart';
import '../../schedule/presentation/widgets/roster.dart' show groupStaff, groupTitle, staffRole;

/// Screen 4: the 45-hour counter. Each person's week (45 h normal +
/// overtime) and season overtime against the 270 h cap.
class TeamHoursPage extends ConsumerWidget {
  const TeamHoursPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final view = ref.watch(planViewProvider);
    final season = ref.watch(seasonOvertimeProvider);
    final wide = isWide(context);
    if (view == null) {
      return PageFrame(location: '/ekip', hero: HeroMessage(text: l.noPlanYet), children: const []);
    }
    final schedule = view.schedule;
    final fatigue = ref.watch(planFatigueProvider(schedule.id, schedule.version, schedule.updated)).value;
    final cfg = view.club.config;
    final staff = view.club.planned;
    final weekOt = {for (final e in staff) e.id: view.plan.weeklyOvertime(e.id)};
    final totalOt = weekOt.values.fold(0, (a, b) => a + b);
    final over45 = staff.where((e) => view.plan.weeklyHours(e.id) > 45).length;
    final seasonMax = staff.isEmpty
        ? 0.0
        : staff.map((e) => (season[e.id] ?? 0) + (weekOt[e.id] ?? 0)).reduce((a, b) => a > b ? a : b);
    final nearCap = staff.where((e) => (season[e.id] ?? 0) + (weekOt[e.id] ?? 0) >= cfg.otSeasonCap * .8).length;

    final stats = [
      ('$over45', over45 == 0 ? Hc.ok : Hc.terra, l.hStatOver, over45 == 0 ? l.hStatOverNone : l.hStatOverSome),
      ('$totalOt', Hc.navy, l.hStatWeekOt, money(totalOt * cfg.otRateTry)),
      (hours(seasonMax), Hc.gold, l.hStatSeasonMax, l.hStatCap(cfg.otSeasonCap.round())),
      ('$nearCap', nearCap == 0 ? Hc.ok : Hc.terra, l.hStatNearCap, l.hStatNearCapNote),
    ];

    final head = Padding(
      padding: EdgeInsets.fromLTRB(wide ? 0 : 20, wide ? 44 : 18, wide ? 0 : 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Kicker([l.navTeam, weekRangeShort(l, view.plan.weekStart), l.staffN(staff.length)], size: wide ? 12 : 10.5, rule: wide ? 44 : 16),
        SizedBox(height: wide ? 22 : 8),
        Text.rich(TextSpan(children: [
          TextSpan(text: '45 '),
          TextSpan(text: l.hoursTitleB, style: Ht.serif(wide ? 96 : 46, italic: true, weight: 340, color: Hc.navy, spacing: wide ? -3 : -1.4)),
        ]), style: Ht.serif(wide ? 96 : 46, weight: 380, height: .95, spacing: wide ? -3 : -1.4)),
        SizedBox(height: wide ? 20 : 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(l.hoursLede(cfg.otMaxWeek, cfg.otSeasonCap.round()), style: Ht.sans(wide ? 18 : 15, color: Hc.ink2, height: 1.5)),
        ),
        SizedBox(height: wide ? 36 : 20),
        Container(height: 1, color: const Color(0x2414212F)),
        Wrap(children: [
          for (final (i, s) in stats.indexed)
            SizedBox(
              width: wide ? 250 : (MediaQuery.sizeOf(context).width - 40) / 2,
              child: Padding(
                padding: EdgeInsets.fromLTRB(i == 0 || (!wide && i == 2) ? 0 : 18, 18, 12, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.$1, style: Ht.serif(wide ? 54 : 42, weight: 420, color: s.$2, height: 1)),
                  const SizedBox(height: 8),
                  Text(s.$3, style: Ht.sans(14, weight: 650)),
                  Text(s.$4, style: Ht.sans(13, color: Hc.muted)),
                ]),
              ),
            ),
        ]),
      ]),
    );

    final rows = <Widget>[];
    for (final g in groupStaff(view.club).entries) {
      rows.add(GroupRule(groupTitle(l, g.key), l.peopleCount(g.value.length),
          padding: EdgeInsets.fromLTRB(wide ? 28 : 18, 18, wide ? 28 : 18, 8)));
      for (final e in g.value) {
        rows.add(_HoursRow(
          view: view,
          e: e,
          seasonBefore: season[e.id] ?? 0,
          cfg: cfg,
          wide: wide,
          fatigue: fatigue?[e.id],
        ));
      }
    }
    final card = PaperCard(
      clip: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(wide ? 28 : 18, 24, wide ? 28 : 18, 6),
          child: Row(children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${l.hoursCardA} '),
                TextSpan(text: l.hoursCardB, style: Ht.serif(wide ? 32 : 26, italic: true, weight: 350, color: Hc.muted)),
              ]), style: Ht.serif(wide ? 32 : 26, weight: 450, height: 1)),
            ),
            if (wide) ...[
              DotLabel(Hc.navy, l.legendNormal),
              const SizedBox(width: 14),
              DotLabel(Hc.terra, l.legendOvertime),
              const SizedBox(width: 14),
              DotLabel(Hc.sun, l.legendSeason),
            ],
          ]),
        ),
        ...rows,
        const SizedBox(height: 14),
      ]),
    );
    return PageFrame(location: '/ekip', hero: head, children: [
      Padding(padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 14), child: card),
    ]);
  }
}

class _HoursRow extends StatelessWidget {
  const _HoursRow({
    required this.view,
    required this.e,
    required this.seasonBefore,
    required this.cfg,
    required this.wide,
    required this.fatigue,
  });
  final PlanView view;
  final Employee e;
  final double seasonBefore;
  final ClubConfig cfg;
  final bool wide;
  final FatigueReading? fatigue;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final h = view.plan.weeklyHours(e.id);
    final ot = view.plan.weeklyOvertime(e.id);
    final normal = h - ot;
    final seasonNow = seasonBefore + ot;
    final cap = cfg.otSeasonCap;
    final warn = ot > cfg.otMaxWeek || seasonNow > cap;
    final near = seasonNow >= cap * .8;

    final week = LayoutBuilder(builder: (context, box) {
      const scale = 45.0 + 6;
      final w = box.maxWidth;
      return Stack(children: [
        Container(height: 12, decoration: BoxDecoration(color: const Color(0xFFF1E9DC), borderRadius: BorderRadius.circular(6))),
        Container(
          height: 12,
          width: w * normal / scale,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            gradient: const LinearGradient(colors: [Hc.navy, Hc.sea]),
          ),
        ),
        if (ot > 0)
          Positioned(
            left: w * normal / scale + 2,
            child: Container(
              height: 12,
              width: w * ot / scale - 2,
              decoration: BoxDecoration(color: Hc.terra, borderRadius: BorderRadius.circular(6)),
            ),
          ),
        Positioned(left: w * 45 / scale - 1, top: -3, child: Container(width: 2, height: 18, color: Hc.ink.withValues(alpha: .5))),
      ]);
    });

    final seasonBar = LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      return Stack(children: [
        Container(height: 6, decoration: BoxDecoration(color: const Color(0xFFF1E9DC), borderRadius: BorderRadius.circular(3))),
        Container(
          height: 6,
          width: w * (seasonNow / cap).clamp(0, 1),
          decoration: BoxDecoration(color: near ? Hc.terra : Hc.sun, borderRadius: BorderRadius.circular(3)),
        ),
      ]);
    });

    final name = Row(children: [
      Initial(e.initial),
      const SizedBox(width: 11),
      Flexible(child: Text(e.name, overflow: TextOverflow.ellipsis, style: Ht.sans(15, weight: 620))),
      if (e.isKey) Text(' ★', style: Ht.sans(13, color: Hc.sun)),
      const SizedBox(width: 8),
      if (wide) Flexible(child: Text(staffRole(l, cfg, e), overflow: TextOverflow.ellipsis, style: Ht.sans(12.5, color: Hc.muted))),
    ]);

    final total = Text.rich(
      TextSpan(children: [
        TextSpan(text: hours(h), style: Ht.sans(16, weight: 700, color: h > 45 ? Hc.terra : Hc.ink)),
        TextSpan(text: ' ${l.hoursUnit}', style: Ht.sans(12.5, color: Hc.muted)),
        if (ot > 0) TextSpan(text: '  +$ot', style: Ht.sans(12.5, weight: 700, color: Hc.terra)),
      ]),
    );

    final seasonText = Text(l.seasonOf(hours(seasonNow), cap.round()),
        style: Ht.sans(12.5, weight: near ? 650 : 450, color: near ? Hc.terra : Hc.muted));
    final reading = fatigue;
    final badge = reading == null ? null : _FatigueBadge(reading: reading, employeeName: e.name);

    if (!wide) {
      return Container(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: name), total]),
          const SizedBox(height: 8),
          week,
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: seasonBar),
            const SizedBox(width: 10),
            seasonText,
            if (badge != null) ...[const SizedBox(width: 10), badge],
          ]),
        ]),
      );
    }
    return Tooltip(
      message: warn ? l.hoursWarn : '',
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
        child: Row(children: [
          SizedBox(width: 240, child: name),
          Expanded(flex: 5, child: week),
          const SizedBox(width: 18),
          SizedBox(width: 90, child: total),
          const SizedBox(width: 18),
          Expanded(flex: 3, child: seasonBar),
          const SizedBox(width: 12),
          SizedBox(width: 92, child: seasonText),
          if (badge != null) ...[
            const SizedBox(width: 12),
            SizedBox(width: 168, child: Align(alignment: Alignment.centerLeft, child: badge)),
          ],
        ]),
      ),
    );
  }
}

class _FatigueBadge extends StatelessWidget {
  const _FatigueBadge({required this.reading, required this.employeeName});

  final FatigueReading reading;
  final String employeeName;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final (level, ink, fill) = switch (reading.level) {
      FatigueLevel.low => (l.fatigueLow, Hc.ok, Hc.okTint),
      FatigueLevel.medium => (l.fatigueMedium, Hc.gold, Hc.sunTint),
      FatigueLevel.high => (l.fatigueHigh, Hc.terraInk, Hc.terraTint),
    };
    final label = l.fatigueBadge(reading.score, level);
    final round = BorderRadius.circular(14);
    return Material(
      color: fill,
      borderRadius: round,
      child: InkWell(
        borderRadius: round,
        onTap: () => _showDetails(context, l, label),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(label, style: Ht.sans(12, color: ink, weight: 650)),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, L10n l, String label) {
    final rule = switch (reading.strongestRule) {
      'hours_and_run' => l.fatigueHoursAndRun,
      'hours_and_late' => l.fatigueHoursAndLate,
      'light_hours' => l.fatigueLightHours,
      'normal_and_few' => l.fatigueNormalAndFew,
      'normal_and_short' => l.fatigueNormalAndShort,
      'long_run' => l.fatigueLongRun,
      'many_late' => l.fatigueManyLate,
      'high_hours' => l.fatigueHighHours,
      _ => '',
    };
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Hc.surface,
      showDragHandle: true,
      builder: (context) => SafeArea(
        // The sheet's width is loose; without this it shrinks to the text.
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(employeeName, style: Ht.serif(26)),
              const SizedBox(height: 4),
              Text(label, style: Ht.sans(15, weight: 650)),
              const SizedBox(height: 10),
              Text(l.fatigueInputs(hours(reading.weeklyHours), reading.consecutiveDays, reading.lateShifts),
                  style: Ht.sans(14, color: Hc.ink2)),
              if (rule.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(rule, style: Ht.sans(14, color: Hc.muted)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
