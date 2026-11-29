import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/hasir.dart';
import '../../../core/widgets/hicons.dart';
import '../../../l10n/app_localizations.dart';
import '../../requests/presentation/request_card.dart';
import '../../schedule/domain/plan.dart';
import '../../schedule/presentation/plan_view.dart';
import '../../schedule/presentation/widgets/cell_editor.dart' show floorName;
import '../../schedule/presentation/widgets/shift_chip.dart';

/// Screen 6 (employee): my week, my hours, my requests, swaps sent to me.
class MyWeekPage extends ConsumerWidget {
  const MyWeekPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final wide = isWide(context);
    // Signing out rebuilds this page once before the router leaves it.
    final s = ref.watch(authProvider);
    if (s == null) return const SizedBox.shrink();
    final view = ref.watch(publishedViewProvider);
    final reqs = ref.watch(requestsProvider).value ?? const [];
    final season = ref.watch(seasonOvertimeProvider);
    final me = s.employeeId;
    final emp = view?.club.byId(me);
    final assignments = view?.plan.cells[emp?.id];
    final toMe = reqs.where((r) => r.counterpartId == me && r.awaitingCounterpart).toList();
    final mine = reqs.where((r) => r.employeeId == me).toList();

    final head = Padding(
      padding: EdgeInsets.fromLTRB(wide ? 0 : 20, wide ? 44 : 18, wide ? 0 : 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Kicker([l.hello(s.name), if (view != null) weekRangeShort(l, view.plan.weekStart)], size: wide ? 12 : 11, rule: wide ? 44 : 20),
        SizedBox(height: wide ? 22 : 8),
        Text.rich(TextSpan(children: [
          TextSpan(text: '${l.myWeekA} '),
          TextSpan(text: l.myWeekB, style: Ht.serif(wide ? 96 : 50, italic: true, weight: 340, color: Hc.navy, spacing: wide ? -3 : -1.5)),
        ]), style: Ht.serif(wide ? 96 : 50, weight: 380, height: .95, spacing: wide ? -3 : -1.5)),
      ]),
    );

    if (view == null || emp == null || assignments == null) {
      final message = view == null || emp == null ? l.noPublishedPlan : l.notOnPublishedRoster;
      return PageFrame(location: '/haftam', hero: head, children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 14),
          child: PaperCard(padding: const EdgeInsets.all(28), child: Text(message, style: Ht.sans(15, color: Hc.muted))),
        ),
      ]);
    }
    final cfg = view.club.config;
    final h = view.plan.weeklyHours(emp.id);
    final ot = view.plan.weeklyOvertime(emp.id);
    final seasonNow = (season[emp.id] ?? 0) + ot;

    final dayCards = List.generate(7, (d) {
      final a = assignments[d];
      final date = view.plan.day(d);
      final today = d == view.todayIndex;
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: today ? Hc.navyDeep : Hc.paper,
          borderRadius: BorderRadius.circular(24),
          boxShadow: Hs.card,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(upperTr(dayLong(l)[d]), style: Ht.mono(10.5, spacing: .14, color: today ? const Color(0xFFE9C27A) : Hc.muted)),
          Text('${date.day}', style: Ht.serif(34, weight: 420, height: 1.05, color: today ? Hc.cream : Hc.ink)),
          const SizedBox(height: 10),
          // A rest or leave chip is see-through; on today's navy card it
          // gets a paper backing to stay readable.
          DecoratedBox(
            decoration: BoxDecoration(color: today ? Hc.paper : null, borderRadius: BorderRadius.circular(15)),
            child: ShiftChip(shift: a.shift, label: shiftName(l, a.shift, sick: view.sickAt(emp.id, d)), overtime: a.overtimeH),
          ),
          const SizedBox(height: 8),
          Text(
            a.shift.works && a.position != null
                ? '${cfg.label(a.position)}\n${floorName(l, cfg.floorOf(a.position!, morning: a.shift == Shift.morning))} · ${a.shift == Shift.morning ? '08:30–16:30' : '13:30–21:30'}'
                // A rest day and an approved leave both read "İzin";
                // the line under the chip says which one it is.
                : '${a.shift == Shift.leave ? l.leaveSub : l.dayOffSub}\n',
            style: Ht.sans(12.5, color: today ? const Color(0xFFC9D3DE) : Hc.muted, height: 1.35),
          ),
        ]),
      );
    });

    final days = LayoutBuilder(builder: (context, constraints) {
      const gap = 10.0;
      final width = wide ? 150.0 : (constraints.maxWidth - gap) / 2;
      final perRow = wide ? (constraints.maxWidth + gap) ~/ (width + gap) : 2;
      return Column(children: [
        for (var start = 0; start < dayCards.length; start += perRow) ...[
          if (start > 0) const SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (index, card) in dayCards.skip(start).take(perRow).indexed) ...[
                if (index > 0) const SizedBox(width: gap),
                SizedBox(width: width, child: card),
              ],
            ]),
          ),
        ],
      ]);
    });

    final hoursCard = PaperCard(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l.myHours, style: Ht.serif(22, weight: 480)),
        const SizedBox(height: 12),
        Text.rich(TextSpan(children: [
          TextSpan(text: hours(h), style: Ht.serif(54, weight: 420, color: h > 45 ? Hc.terra : Hc.navy, height: 1)),
          TextSpan(text: ' / 45 ${l.hoursUnit}', style: Ht.sans(15, color: Hc.muted)),
        ])),
        const SizedBox(height: 6),
        Text(ot == 0 ? l.noOvertimeThisWeek : l.overtimeThisWeek(ot, money(ot * cfg.otRateTry)), style: Ht.sans(13.5, color: Hc.ink2)),
        const SizedBox(height: 16),
        Text(l.seasonOf(hours(seasonNow), cfg.otSeasonCap.round()), style: Ht.sans(13, weight: 600)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (seasonNow / cfg.otSeasonCap).clamp(0, 1),
            minHeight: 8,
            color: Hc.sun,
            backgroundColor: const Color(0xFFF1E9DC),
          ),
        ),
      ]),
    );

    final reqCard = PaperCard(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(l.myRequests, style: Ht.serif(22, weight: 480))),
          GhostPill(label: l.newRequest, icon: HIcon.plus, height: 38, onPressed: () => context.go('/talepler')),
        ]),
        const SizedBox(height: 10),
        for (final r in toMe)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Tap(
              onTap: () => context.go('/talepler?id=${r.id}'),
              child: Notice(l.swapAsksYou(view.club.byId(r.employeeId)?.name ?? '?'), error: true),
            ),
          ),
        if (mine.isEmpty) Text(l.noRequestsYet, style: Ht.sans(14, color: Hc.muted)),
        for (final r in mine.take(4))
          Tap(
            onTap: () => context.go('/talepler?id=${r.id}'),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
              child: Row(children: [
                Expanded(
                  child: Text(r.rawText,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Ht.serif(15, italic: true, weight: 380, opsz: 16)),
                ),
                const SizedBox(width: 10),
                Text(statusName(l, r, viewer: me), style: Ht.sans(12.5, weight: 650, color: Hc.muted)),
              ]),
            ),
          ),
      ]),
    );

    return PageFrame(location: '/haftam', hero: head, children: [
      Padding(padding: EdgeInsets.symmetric(horizontal: wide ? 0 : 14), child: days),
      SizedBox(height: wide ? 28 : 16),
      if (wide)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(width: 420, child: hoursCard),
            const SizedBox(width: 28),
            Expanded(child: reqCard),
          ]),
        )
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(children: [hoursCard, const SizedBox(height: 16), reqCard]),
        ),
    ]);
  }
}
