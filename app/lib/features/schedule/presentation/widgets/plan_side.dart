import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/data/providers.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/util/format.dart';
import '../../../../core/widgets/hasir.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../requests/presentation/request_card.dart';
import '../../domain/plan.dart';
import '../plan_view.dart';

/// Right-hand column of the plan page: the pending request, the owner at
/// the register, the week's coverage and the engine's note.
class PlanSide extends ConsumerWidget {
  const PlanSide({super.key, required this.view, this.compact = false});
  final PlanView view;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(authProvider)?.isManager ?? false;
    final reqs = ref.watch(requestsProvider).value ?? const [];
    final pending = reqs.where((r) => r.open && !r.awaitingCounterpart).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (manager && pending.isNotEmpty) ...[
        PendingRequestCard(request: pending.first, more: pending.length - 1),
        const SizedBox(height: 20),
      ],
      _OwnerCard(view: view),
      const SizedBox(height: 20),
      CoverageCard(view: view),
      const SizedBox(height: 20),
      _EngineNote(view: view),
    ]);
  }
}

class _OwnerCard extends StatelessWidget {
  const _OwnerCard({required this.view});
  final PlanView view;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final spells = view.coverage.ownerSpells();
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l.ownerAtRegister, style: Ht.serif(22, weight: 480, spacing: -.2, opsz: 48)),
        const SizedBox(height: 4),
        if (spells.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l.ownerAtRegisterNone, style: Ht.sans(14, color: Hc.muted, height: 1.4)),
          ),
        for (final (i, s) in spells.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: i == spells.length - 1 ? null : const Border(bottom: BorderSide(color: Hc.line)),
            ),
            child: Row(children: [
              Text('${dayShort(l)[s.day]} ${view.plan.day(s.day).day} · ${s.shift == Shift.morning ? l.morningLower : l.eveningLower}',
                  style: Ht.sans(14, weight: 650)),
              const Spacer(),
              Container(width: 8, height: 8, decoration: const BoxDecoration(color: Hc.terra, shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  s.absentCashiers.isEmpty
                      ? l.hoursShort(s.hours)
                      : l.isOff(s.absentCashiers.map((e) => e.name).join(', ')),
                  overflow: TextOverflow.ellipsis,
                  style: Ht.sans(14, color: Hc.muted),
                ),
              ),
            ]),
          ),
      ]),
    );
  }
}

/// Morning and evening headcount per day against need (web.html .cov).
class CoverageCard extends StatelessWidget {
  const CoverageCard({super.key, required this.view});
  final PlanView view;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cov = view.coverage;
    var maxNeed = 1;
    for (var d = 0; d < 7; d++) {
      for (final s in [Shift.morning, Shift.evening]) {
        final (h, n) = cov.shiftCount(d, s);
        maxNeed = [maxNeed, h, n].reduce((a, b) => a > b ? a : b);
      }
    }
    const barArea = 118.0;
    final unit = barArea / maxNeed;
    Widget bar(int d, Shift s) {
      final (have, need) = cov.shiftCount(d, s);
      final gap = need - have;
      return Tooltip(
        message: '${s == Shift.morning ? l.shiftMorning : l.shiftEvening}: $have / $need',
        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (gap > 0)
            Container(
              width: 13,
              height: gap * unit,
              margin: const EdgeInsets.only(bottom: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: Hc.terra, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: CustomPaint(painter: HatchPainter(const Color(0x2EB4521C), gap: 5, width: 2)),
              ),
            ),
          Container(
            width: 13,
            height: have * unit,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: s == Shift.morning ? const [Hc.sunLight, Hc.sun] : const [Color(0xFF2E6A9C), Color(0xFF1E4A73)],
              ),
            ),
          ),
        ]),
      );
    }

    return PaperCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(l.weekCoverage, style: Ht.serif(22, weight: 480, spacing: -.2, opsz: 48))),
          Text(l.peopleVsNeed, style: Ht.sans(12.5, color: Hc.muted)),
        ]),
        const SizedBox(height: 18),
        SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var d = 0; d < 7; d++)
              Expanded(
                child: Column(children: [
                  Expanded(
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      bar(d, Shift.morning),
                      const SizedBox(width: 4),
                      bar(d, Shift.evening),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Text(upperTr(dayShort(l)[d]),
                      style: Ht.mono(10.5,
                          spacing: .1,
                          weight: d == view.todayIndex ? 600 : 450,
                          color: d == view.todayIndex ? Hc.ink : Hc.muted)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 14, children: [
          DotLabel(Hc.sun, l.morningLower),
          DotLabel(const Color(0xFF24557F), l.eveningLower),
          DotLabel(Hc.terra, l.gapLower, outline: true),
        ]),
      ]),
    );
  }
}

class _EngineNote extends StatelessWidget {
  const _EngineNote({required this.view});
  final PlanView view;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cov = view.coverage;
    final m = view.schedule.evaluation;
    // The week's figures come from the evaluation stored with this plan
    // version, the one Raporlar reads; the app's own count only stands in
    // for a version that has none.
    final (under, peak) = m == null
        ? cov.understaffedHours()
        : (m.m('understaffed_hours').round(), m.m('understaffed_peak_hours').round());
    final info = view.schedule.solverInfo;
    final solver = '${info['solver'] ?? 'memetic_ga'}';
    // the product's solver: the memetic GA now, the plain GA in older plans
    final genetic = solver == 'memetic_ga' || solver == 'ga';
    final runtime = (info['runtime_s'] as num?)?.toDouble();
    final quote = under == 0 ? l.noteQuoteFull : l.noteQuoteGap(under, peak);
    final body = StringBuffer();
    body.write(genetic || solver == 'hand'
        ? l.noteBodyGa(runtime == null ? '–' : runtime.toStringAsFixed(1).replaceAll('.', localeOf(context) == 'tr' ? ',' : '.'))
        : l.noteBodyOther(solver));
    body.write(' ');
    body.write(view.schedule.violations.isEmpty ? l.noteBodyClean : l.noteBodyViolations(view.schedule.violations.length));
    if (m != null) {
      body.write(' ');
      body.write(l.noteBodyCost(money(m.m('real_cost_try')), money(m.objectiveTry)));
    }
    return NotePanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('“$quote”', style: Ht.serif(21, italic: true, weight: 380, height: 1.3, opsz: 36)),
        const SizedBox(height: 12),
        Text(body.toString(), style: Ht.sans(14, color: Hc.ink2, height: 1.6)),
        if (view.schedule.violations.isNotEmpty) ...[
          const SizedBox(height: 8),
          Notice(view.schedule.violations.first.message),
        ],
        const SizedBox(height: 14),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in [
            genetic ? l.tagGa : upperTr(solver),
            l.tagRules,
            'PLAN V${view.schedule.version}',
          ])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(color: const Color(0x0F14212F), borderRadius: BorderRadius.circular(8)),
              child: Text(t, style: Ht.mono(11, spacing: .06, color: Hc.ink2)),
            ),
        ]),
      ]),
    );
  }
}

/// Link to the requests screen for one request.
void openRequest(BuildContext context, String id) => context.go('/talepler?id=$id');
