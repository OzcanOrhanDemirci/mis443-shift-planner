import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/hasir.dart';
import '../../../core/widgets/hicons.dart';
import '../../../l10n/app_localizations.dart';
import '../../club/domain/club.dart';
import '../../schedule/domain/plan.dart';
import '../domain/request.dart';
import 'request_actions.dart';

String intentName(L10n l, ReqIntent i) => switch (i) {
      ReqIntent.absence => l.intentAbsence,
      ReqIntent.leaveRequest => l.intentLeave,
      ReqIntent.swap => l.intentSwap,
      ReqIntent.availability => l.intentAvailability,
      ReqIntent.overtimeOffer => l.intentOvertime,
      ReqIntent.late => l.intentLate,
      ReqIntent.other => l.intentOther,
    };

/// [viewer] is the signed-in employee, if any: the colleague a swap is
/// addressed to reads it from their own side.
String statusName(L10n l, ShiftRequest r, {String? viewer}) {
  if (r.open && r.needsClarification) return l.statusNeedsClarification;
  final mine = viewer != null && viewer == r.counterpartId;
  return switch (r.status) {
      RequestStatus.pending => !r.isSwap ? l.statusPending : (mine ? l.statusAwaitingYou : l.statusAwaitingCounterpart),
      RequestStatus.counterpartAccepted => mine ? l.statusYouAccepted : l.statusCounterpartAccepted,
      RequestStatus.counterpartDeclined => mine ? l.statusYouDeclined : l.statusCounterpartDeclined,
      RequestStatus.approved => l.statusApproved,
      RequestStatus.rejected => l.statusRejected,
      RequestStatus.needsClarification => l.statusNeedsClarification,
    };
}

String sourceName(L10n l, RequestSource s) => switch (s) {
      RequestSource.share => 'WhatsApp',
      RequestSource.manager => l.sourceManager,
      RequestSource.app => l.sourceApp,
    };

String shiftWord(L10n l, String? code) => switch (code) {
      'MORNING' => l.morningLower,
      'EVENING' => l.eveningLower,
      'NIGHT' => l.nightLower,
      'ALL' => l.allDayLower,
      _ => '',
    };

/// "İzin günü takası · Cmt 25 ↔ Paz 26 · akşam vardiyası"
String requestMeta(L10n l, ShiftRequest r) {
  final p = r.parsed;
  if (p == null) return l.notParsedYet;
  final days = dayShort(l);
  final dates = [for (final d in p.resolvedDates) '${days[d.weekday - 1]} ${d.day}'];
  final parts = <String>[
    intentName(l, p.intent),
    if (dates.isNotEmpty) dates.join(' ⇄ '),
    if (p.shift != null && shiftWord(l, p.shift).isNotEmpty) l.shiftOfDay(shiftWord(l, p.shift)),
  ];
  return parts.join(' · ');
}

/// Steps of the pipeline: understood, solved, checked, explained.
List<bool> requestSteps(ShiftRequest r) => r.open && r.needsClarification ? const [false, false, false, false] : [
      r.parsed != null && !r.parsed!.needsClarification,
      r.check != null,
      r.check != null && r.check!.violations.isEmpty,
      (r.explanation ?? '').isNotEmpty,
    ];

/// The navy card of the plan page (web.html .req).
class PendingRequestCard extends ConsumerWidget {
  const PendingRequestCard({super.key, required this.request, this.more = 0});
  final ShiftRequest request;
  final int more;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final club = ref.watch(clubProvider).value;
    final st = ref.watch(requestActionsProvider);
    final r = request;
    final a = club?.byId(r.employeeId);
    final b = club?.byId(r.counterpartId);
    final steps = requestSteps(r);
    final c = r.needsClarification ? null : r.check;
    final hoursOk = c?.plan == null
        ? null
        : [a, b].whereType<Employee>().every((e) => (c!.plan!.weeklyHours(e.id)) <= 45);
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: Container(
        decoration: const BoxDecoration(
          color: Hc.navyDeep,
          boxShadow: [BoxShadow(color: Color(0xCC0F2539), offset: Offset(0, 34), blurRadius: 60, spreadRadius: -34)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 74,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/tex/wicker.jpg', repeat: ImageRepeat.repeat, scale: 768 / 260, fit: BoxFit.none),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x260F2539), Color(0xD90F2539)]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF08A4B),
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0x38F08A4B), spreadRadius: 4)],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(upperTr(more > 0 ? l.pendingRequestMore(more) : l.pendingRequest),
                      style: Ht.mono(11.5, spacing: .16, color: Hc.sunPale)),
                  const SizedBox(width: 10),
                  // "Bekleyen talep · +2" beside "yönetici girdi · 14:00" is
                  // a few pixels wider than the card: the source line gives.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomRight,
                      child: Text('${sourceName(l, r.source)} · ${hm(r.created)}',
                          style: Ht.mono(11.5, spacing: 0, color: const Color(0xFFC9D3DE))),
                    ),
                  ),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: a?.name ?? '?'),
                  if (b != null) ...[
                    TextSpan(text: ' & ', style: Ht.serif(38, italic: true, weight: 340, color: Hc.sunPale)),
                    TextSpan(text: b.name),
                  ],
                ]),
                style: Ht.serif(38, weight: 420, color: const Color(0xFFF5EFE4), height: 1, spacing: -.8),
              ),
              const SizedBox(height: 8),
              Text(requestMeta(l, r), style: Ht.sans(13.5, color: const Color(0xFFC9D3DE))),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: const BoxDecoration(
                  color: Color(0x12FFFFFF),
                  borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(4), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
                ),
                child: Text('“${r.rawText}”',
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: Ht.serif(15.5, italic: true, weight: 380, color: const Color(0xFFEDE6DA), height: 1.45, opsz: 18)),
              ),
              const SizedBox(height: 18),
              StepRail(done: steps, labels: [l.stepUnderstand, l.stepSolve, l.stepCheck, l.stepExplain]),
              const SizedBox(height: 16),
              Container(height: 1, color: const Color(0x1AFFFFFF)),
              const SizedBox(height: 14),
              Row(children: [
                HIconView(c == null ? HIcon.clock : (c.violations.isEmpty ? HIcon.check : HIcon.alert),
                    size: 16, stroke: 2.6, color: c == null ? Hc.sunPale : (c.violations.isEmpty ? const Color(0xFF9FD3A6) : const Color(0xFFF08A4B))),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    c == null
                        ? l.checkNotYet
                        : c.violations.isEmpty
                            ? (hoursOk == true ? l.checkCleanHours : l.checkClean)
                            : '${l.checkViolations(c.violations.length)}\n${c.violations.first.message}',
                    style: Ht.sans(13.5, color: const Color(0xFFD7E0E8)),
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(
                  child: _DarkGhost(label: l.review, onTap: () => context.go('/talepler?id=${r.id}')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GoldPill(
                    label: l.approve,
                    busy: st.busy(r.id),
                    onPressed: c != null && c.violations.isEmpty && !r.awaitingCounterpart
                        ? () => ref.read(requestActionsProvider.notifier).approve(r)
                        : null,
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _DarkGhost extends StatelessWidget {
  const _DarkGhost({required this.label, this.onTap});
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        child: Container(
          height: 48,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0x38FFFFFF)),
          ),
          child: Text(label, style: Ht.sans(15, weight: 700, color: const Color(0xFFF5EFE4))),
        ),
      );
}

/// Four gold check circles on a line (web.html .steps).
class StepRail extends StatelessWidget {
  const StepRail({super.key, required this.done, required this.labels, this.dark = true});
  final List<bool> done;
  final List<String> labels;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final bg = dark ? Hc.navyDeep : Hc.paper;
    return SizedBox(
      height: 56,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth / labels.length;
        return Stack(children: [
          Positioned(
            left: w / 2,
            right: w / 2,
            top: 13,
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: dark ? const [Hc.sun, Hc.sunPale] : const [Hc.sun, Hc.sunPale]),
              ),
            ),
          ),
          Row(children: [
            for (var i = 0; i < labels.length; i++)
              SizedBox(
                width: w,
                child: Column(children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: done[i] ? Hc.sun : bg,
                      shape: BoxShape.circle,
                      border: done[i] ? null : Border.all(color: Hc.sun, width: 1.6),
                      boxShadow: [BoxShadow(color: bg, spreadRadius: 5)],
                    ),
                    child: done[i] ? const HIconView(HIcon.check, size: 14, color: Hc.navyDeep, stroke: 3) : null,
                  ),
                  const SizedBox(height: 7),
                  Text(labels[i], style: Ht.sans(12.5, weight: 650, color: dark ? const Color(0xFFF5EFE4) : Hc.ink)),
                ]),
              ),
          ]),
        ]);
      }),
    );
  }
}

String reasonName(L10n l, String? r) => switch (r) {
      'sick' => l.reasonSick,
      'family' => l.reasonFamily,
      'personal' => l.reasonPersonal,
      'other' => l.reasonOther,
      _ => '–',
    };

/// An absence is the person's own sick leave ("Rapor") only when the request
/// says so; any other approved absence is leave ("İzin").
bool isSickLeave(ShiftRequest r) => r.parsed?.reason == 'sick';

/// Engine diff cell ("MORNING/KITCHEN+1h", "OFF") in plain Turkish. [sick]
/// names a leave cell "Rapor". [forText] gives the form a sentence can
/// carry: the weekly day off by its full name, overtime as "(+3 saat)".
String diffCell(L10n l, ClubConfig club, String code, {bool sick = false, bool forText = false}) {
  final parts = code.split('/');
  final shift = Shift.parse(parts.first);
  if (!shift.works) {
    return switch (shift) {
      Shift.leave => sick ? l.shiftSick : l.shiftLeave,
      _ => forText ? l.cellOffDay : l.shiftOff,
    };
  }
  var pos = parts.length > 1 ? parts[1] : '';
  var ot = '';
  final plus = pos.indexOf('+');
  if (plus >= 0) {
    final h = pos.substring(plus + 1).replaceAll('h', '');
    ot = forText ? ' (+$h ${l.hoursUnit})' : ' +$h ${l.hoursAbbr}';
    pos = pos.substring(0, plus);
  }
  final name = shift == Shift.morning ? l.shiftMorning : (shift == Shift.evening ? l.shiftEvening : l.shiftNight);
  return '$name · ${club.label(pos)}$ot';
}
