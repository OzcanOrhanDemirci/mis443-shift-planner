import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/hasir.dart';
import '../../../l10n/app_localizations.dart';
import '../../schedule/domain/plan.dart';

/// Screen 7: the week's metrics as the engine scored them, and the season
/// so far in TRY (latest published version of each week).
class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final wide = isWide(context);
    final all = ref.watch(schedulesProvider).value ?? const <Schedule>[];
    final cur = ref.watch(currentScheduleProvider);
    final latest = <DateTime, Schedule>{};
    for (final s in all) {
      if (!s.published || s.evaluation == null) continue;
      final c = latest[s.weekStart];
      if (c == null || c.version < s.version) latest[s.weekStart] = s;
    }
    final weeks = latest.values.toList()..sort((a, b) => a.weekStart.compareTo(b.weekStart));
    double sum(String k) => weeks.fold(0.0, (a, s) => a + s.evaluation!.m(k));
    final ev = cur?.evaluation;
    final rate = ref.watch(clubProvider).value?.config.ownerCashTry ?? 500;

    final head = Padding(
      padding: EdgeInsets.fromLTRB(wide ? 0 : 20, wide ? 44 : 18, wide ? 0 : 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker([l.navReports, l.weeksN(weeks.length), l.currencyTry], size: wide ? 12 : 10.5),
          SizedBox(height: wide ? 22 : 8),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${l.reportsTitleA} '),
                TextSpan(
                  text: l.reportsTitleB,
                  style: Ht.serif(wide ? 96 : 46, italic: true, weight: 340, color: Hc.navy, spacing: wide ? -3 : -1.4),
                ),
              ],
            ),
            style: Ht.serif(wide ? 96 : 46, weight: 380, height: .95, spacing: wide ? -3 : -1.4),
          ),
          SizedBox(height: wide ? 20 : 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 660),
            child: Text(l.reportsLede, style: Ht.sans(wide ? 18 : 15, color: Hc.ink2, height: 1.5)),
          ),
        ],
      ),
    );

    final weekCard = PaperCard(
      padding: EdgeInsets.all(wide ? 28 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${l.thisWeek} '),
                TextSpan(
                  text: cur == null ? '' : weekRangeShort(l, cur.weekStart),
                  style: Ht.serif(26, italic: true, weight: 350, color: Hc.muted),
                ),
              ],
            ),
            style: Ht.serif(26, weight: 450, height: 1),
          ),
          const SizedBox(height: 18),
          if (ev == null)
            Text(l.noEvaluation, style: Ht.sans(14, color: Hc.muted))
          else
            for (final (label, value, note) in [
              (l.mViolations, '${(ev.m('n_hard_violations')).round()}', l.mViolationsNote),
              (
                l.mUnderstaffed,
                l.hoursValue(hours(ev.m('understaffed_hours'))),
                l.mUnderstaffedNote(hours(ev.m('understaffed_peak_hours'))),
              ),
              (
                l.mOwnerCash,
                l.hoursValue(hours(ev.m('owner_cash_hours'))),
                '${l.ownerTimeCost}: ${money(ev.m('owner_cash_hours') * rate)}',
              ),
              (l.mOvertime, l.hoursValue(hours(ev.m('overtime_hours'))), money(ev.m('overtime_try'))),
              (l.mTurnarounds, '${ev.m('evening_to_morning').round()}', l.mTurnaroundsNote),
              (l.mMaxWeek, l.hoursValue(hours(ev.m('max_weekly_hours'))), l.mMaxWeekNote),
              (l.mRealCost, money(ev.m('real_cost_try')), l.mRealCostNote),
              (l.mObjective, money(ev.objectiveTry), l.mObjectiveNote),
            ])
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: Hc.line, style: BorderStyle.solid),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: Ht.sans(14.5, weight: 650)),
                          Text(note, style: Ht.sans(12.5, color: Hc.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(value, style: Ht.serif(24, weight: 430)),
                  ],
                ),
              ),
        ],
      ),
    );

    final maxCost = weeks.isEmpty ? 1.0 : weeks.map((s) => s.evaluation!.objectiveTry).reduce((a, b) => a > b ? a : b);
    final seasonCard = PaperCard(
      padding: EdgeInsets.all(wide ? 28 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: '${l.seasonSoFar} '),
                TextSpan(
                  text: l.publishedWeeks,
                  style: Ht.serif(26, italic: true, weight: 350, color: Hc.muted),
                ),
              ],
            ),
            style: Ht.serif(26, weight: 450, height: 1),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 28,
            runSpacing: 18,
            children: [
              for (final (v, label, c) in [
                (money(sum('real_cost_try')), l.sRealCost, Hc.navy),
                (money(sum('overtime_try')), l.sOvertime, Hc.terra),
                (money(sum('owner_cash_hours') * rate), l.sOwnerCash, Hc.gold),
                (l.hoursValue(hours(sum('understaffed_hours'))), l.sUnderstaffed, Hc.ink),
              ])
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v, style: Ht.serif(wide ? 38 : 30, weight: 420, color: c, height: 1)),
                    const SizedBox(height: 6),
                    Text(label, style: Ht.sans(13, color: Hc.muted)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Expanded(child: Text(l.weeklyCostChart, style: Ht.sans(14, weight: 650))),
              DotLabel(Hc.navy, l.legendReal),
              const SizedBox(width: 12),
              DotLabel(Hc.sun, l.legendAssumed),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 190,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final s in weeks)
                  Flexible(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 72),
                      child: Tooltip(
                        message:
                            '${weekRangeShort(l, s.weekStart)}\n${l.legendReal}: ${money(s.evaluation!.m('real_cost_try'))}\n'
                            '${l.legendAssumed}: ${money(s.evaluation!.m('assumed_cost_try'))}',
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: wide ? 5 : 3),
                          // Bars share one baseline: their heights come from
                          // the room left above the date, and the date stays
                          // on one line, so a tall week cannot push its bar
                          // below the others on a narrow phone.
                          child: Column(
                            children: [
                              Expanded(
                                child: LayoutBuilder(builder: (context, box) {
                                  final room = math.max(0.0, box.maxHeight - 20);
                                  final real = (room * s.evaluation!.m('real_cost_try') / maxCost).clamp(2.0, room);
                                  final assumed = math.min(room * s.evaluation!.m('assumed_cost_try') / maxCost, room - real);
                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text('${(s.evaluation!.objectiveTry / 1000).round()}k',
                                            maxLines: 1, style: Ht.mono(10, spacing: 0)),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        height: assumed,
                                        decoration: const BoxDecoration(
                                          borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [Hc.sunLight, Hc.sun],
                                          ),
                                        ),
                                      ),
                                      Container(height: real, color: Hc.navy),
                                    ],
                                  );
                                }),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 14,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(dayMonthShort(s.weekStart), maxLines: 1, style: Ht.mono(10, spacing: 0)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(l.costNote(money(rate)), style: Ht.sans(12.5, color: Hc.muted, height: 1.45)),
        ],
      ),
    );

    return PageFrame(
      location: '/raporlar',
      hero: head,
      children: [
        if (wide) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 460, child: weekCard),
              const SizedBox(width: 28),
              Expanded(child: seasonCard),
            ],
          ),
        ] else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(children: [weekCard, const SizedBox(height: 16), seasonCard]),
          ),
      ],
    );
  }
}
