import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/shell.dart';
import '../../../core/data/backend.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/hasir.dart';
import '../../../core/widgets/hicons.dart';
import '../../../l10n/app_localizations.dart';
import '../../club/domain/club.dart';
import '../../schedule/domain/plan.dart';
import '../../schedule/presentation/widgets/shift_chip.dart';
import '../domain/request.dart';
import 'request_actions.dart';
import 'request_card.dart';
import 'share_intake.dart';

/// Screen 5: requests. Free text in (typed, pasted, or shared from
/// WhatsApp on Android) -> what was understood -> rule check, proposed
/// change and explanation -> decision.
class RequestsPage extends ConsumerStatefulWidget {
  const RequestsPage({super.key, this.selectedId});
  final String? selectedId;
  @override
  ConsumerState<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends ConsumerState<RequestsPage> {
  final _desktopDetailKey = GlobalKey();
  String? selected;

  @override
  void initState() {
    super.initState();
    selected = widget.selectedId;
  }

  @override
  void didUpdateWidget(RequestsPage old) {
    super.didUpdateWidget(old);
    if (widget.selectedId != null && widget.selectedId != old.selectedId) selected = widget.selectedId;
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final s = ref.watch(authProvider);
    final list = ref.watch(requestsProvider).value ?? const [];
    final club = ref.watch(clubProvider).value;
    final wide = isWide(context);
    final manager = s?.isManager ?? false;
    ref.listen(requestActionsProvider, (_, next) {
      if (next.error != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(next.error!),
          backgroundColor: Hc.terraInk,
          width: wide ? 460 : null,
        ));
        ref.read(requestActionsProvider.notifier).clearError();
      }
    });
    if (s == null) return const SizedBox.shrink();
    if (club == null) {
      return const PageFrame(location: '/talepler', hero: HeroMessage(), children: []);
    }
    final toMe = manager ? <ShiftRequest>[] : list.where((r) => r.counterpartId == s.employeeId).toList();
    final mine = manager ? list : list.where((r) => r.employeeId == s.employeeId).toList();
    final open = mine.where((r) => r.open).toList();
    final closed = mine.where((r) => !r.open).toList();
    final sel = list.where((r) => r.id == selected).firstOrNull ?? (wide ? (open.firstOrNull ?? mine.firstOrNull) : null);

    final listCol = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Composer(club: club, session: s),
      if (toMe.isNotEmpty) ...[
        const SizedBox(height: 26),
        _ListTitle(l.swapsToMe, toMe.length),
        for (final r in toMe) _Row(r: r, club: club, selected: r.id == sel?.id, onTap: () => _open(r)),
      ],
      const SizedBox(height: 26),
      _ListTitle(l.openRequests, open.length),
      if (open.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: NotePanel(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Text(l.noOpenRequests, style: Ht.sans(14, color: Hc.muted)),
          ),
        ),
      for (final r in open) _Row(r: r, club: club, selected: r.id == sel?.id, onTap: () => _open(r)),
      if (closed.isNotEmpty) ...[
        const SizedBox(height: 26),
        _ListTitle(l.closedRequests, closed.length),
        for (final r in closed) _Row(r: r, club: club, selected: r.id == sel?.id, onTap: () => _open(r)),
      ],
    ]);

    final head = Padding(
      padding: EdgeInsets.fromLTRB(wide ? 0 : 20, wide ? 44 : 18, wide ? 0 : 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Kicker([l.navRequests, l.openCount(open.length)], size: wide ? 12 : 11),
        SizedBox(height: wide ? 22 : 8),
        Text.rich(TextSpan(children: [
          TextSpan(text: '${l.requestsTitleA} '),
          TextSpan(text: l.requestsTitleB, style: Ht.serif(wide ? 96 : 46, italic: true, weight: 340, color: Hc.navy, spacing: wide ? -3 : -1.4)),
        ]), style: Ht.serif(wide ? 96 : 46, weight: 380, height: .95, spacing: wide ? -3 : -1.4)),
        SizedBox(height: wide ? 20 : 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Text(manager ? l.requestsLedeManager : l.requestsLedeEmployee, style: Ht.sans(wide ? 18 : 15, color: Hc.ink2, height: 1.5)),
        ),
      ]),
    );

    if (!wide) {
      return PageFrame(location: '/talepler', hero: head, children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: listCol),
      ]);
    }
    return PageFrame(location: '/talepler', hero: head, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 440, child: listCol),
        const SizedBox(width: 28),
        Expanded(
          child: sel == null
              ? PaperCard(padding: const EdgeInsets.all(40), child: Text(l.pickRequest, style: Ht.sans(15, color: Hc.muted)))
              : RequestDetail(key: _desktopDetailKey, request: sel, club: club),
        ),
      ]),
    ]);
  }

  void _open(ShiftRequest r) {
    if (isWide(context)) {
      setState(() => selected = r.id);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final detail = _desktopDetailKey.currentContext;
        if (detail == null) return;
        Scrollable.ensureVisible(
          detail,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      });
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      // The sheet covers the page, and with it the page's message bar. A
      // scaffold of its own gives a message (a failed check, a refusal)
      // a place on top of the sheet, where it can be read.
      builder: (_) => Scaffold(
        backgroundColor: Colors.transparent,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(context, rootNavigator: true).maybePop(),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: GestureDetector(onTap: () {}, child: _sheet(r)),
          ),
        ),
      ),
    );
  }

  // The handle stays above the list, so a scrolled sheet keeps its rounded
  // top and its content passes under the handle instead of up to the edge.
  // It opens at its full height: a taller state only left a sliver of the
  // page showing above it.
  Widget _sheet(ShiftRequest r) => DraggableScrollableSheet(
        initialChildSize: .92,
        maxChildSize: .92,
        minChildSize: .5,
        expand: false,
        builder: (context, ctl) => Container(
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(color: Hc.plaster, borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
          child: Column(children: [
            Container(
              width: 40,
              height: 5,
              margin: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: const Color(0xFFD9CCB8), borderRadius: BorderRadius.circular(3)),
            ),
            Expanded(
              child: Consumer(builder: (context, ref, _) {
                final club = ref.watch(clubProvider).value!;
                final cur = (ref.watch(requestsProvider).value ?? const []).where((x) => x.id == r.id).firstOrNull ?? r;
                return ListView(controller: ctl, padding: const EdgeInsets.fromLTRB(10, 0, 10, 40), children: [
                  RequestDetail(request: cur, club: club, compact: true),
                ]);
              }),
            ),
          ]),
        ),
      );
}

class _ListTitle extends StatelessWidget {
  const _ListTitle(this.title, this.n);
  final String title;
  final int n;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
        child: Align(alignment: Alignment.centerLeft, child: GroundLabel(upperTr(title), note: '$n')),
      );
}

class _Row extends ConsumerWidget {
  const _Row({required this.r, required this.club, required this.selected, required this.onTap});
  final ShiftRequest r;
  final Club club;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final viewer = ref.watch(authProvider)?.employeeId;
    final a = club.byId(r.employeeId);
    final b = club.byId(r.counterpartId);
    final days = r.parsed?.resolvedDates.map(dayMonthShort).join(' ⇄ ') ?? '';
    final statusColor = switch (r.status) {
      RequestStatus.approved => Hc.ok,
      RequestStatus.rejected || RequestStatus.counterpartDeclined => Hc.muted,
      RequestStatus.needsClarification => Hc.terra,
      _ => Hc.gold,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tap(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: selected ? Hc.navyDeep : Hc.paper,
            borderRadius: BorderRadius.circular(22),
            boxShadow: selected ? Hs.navyLift : const [BoxShadow(color: Color(0x14503C1E), spreadRadius: 1)],
          ),
          child: Row(children: [
            Initial(a?.initial ?? '?', size: 38, bg: selected ? const Color(0x22FFFFFF) : Hc.chipBg, fg: selected ? Hc.cream : Hc.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(
                    b == null ? (a?.name ?? '?') : '${a?.name} & ${b.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ht.sans(15, weight: 650, color: selected ? Hc.cream : Hc.ink),
                  ),
                  if (days.isNotEmpty)
                    Text(days, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: Ht.mono(10.5, spacing: 0, color: selected ? const Color(0xFFC9D3DE) : Hc.muted)),
                ]),
                const SizedBox(height: 3),
                Text(r.rawText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Ht.serif(14, italic: true, weight: 380, opsz: 14, color: selected ? const Color(0xFFEDE6DA) : Hc.ink2)),
                const SizedBox(height: 6),
                Row(children: [
                  Container(width: 7, height: 7, decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '${statusName(l, r, viewer: viewer)}${r.parsed != null ? ' · ${intentName(l, r.parsed!.intent)}' : ''}',
                      overflow: TextOverflow.ellipsis,
                      style: Ht.sans(12.5, weight: 600, color: selected ? const Color(0xFFD7E0E8) : Hc.muted),
                    ),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// New request box. Windows: paste box; Android also fills it from a share.
class _Composer extends ConsumerStatefulWidget {
  const _Composer({required this.club, required this.session});
  final Club club;
  final Session session;
  @override
  ConsumerState<_Composer> createState() => _ComposerState();
}

class _ComposerState extends ConsumerState<_Composer> {
  final text = TextEditingController();
  String? sender;
  var fromShare = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeShared());
  }

  void _takeShared() {
    if (!mounted) return;
    final t = ref.read(sharedTextProvider.notifier).take();
    if (t != null) {
      setState(() {
        text.text = t;
        sender = null;
        fromShare = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Scrollable.ensureVisible(context, alignment: .07);
      });
    }
  }

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    ref.listen(sharedTextProvider, (_, next) {
      if (next != null) _takeShared();
    });
    final st = ref.watch(requestActionsProvider);
    final manager = widget.session.isManager;
    final people = widget.club.planned;
    final who = manager ? (sender ?? _guessSender(text.text)) : widget.session.employeeId;
    final android = !const bool.fromEnvironment('dart.library.js_util') && Platform.isAndroid;
    return PaperCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(l.newRequest, style: Ht.serif(22, weight: 480, spacing: -.2, opsz: 48)),
          const Spacer(),
          if (fromShare)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: Hc.okTint, borderRadius: BorderRadius.circular(10)),
              child: Text(l.fromWhatsApp, style: Ht.sans(12, weight: 650, color: Hc.ok)),
            ),
        ]),
        const SizedBox(height: 4),
        Text(android ? l.composerHintAndroid : l.composerHintDesktop, style: Ht.sans(13, color: Hc.muted, height: 1.4)),
        const SizedBox(height: 12),
        TextField(
          controller: text,
          minLines: 3,
          maxLines: 6,
          maxLength: 1000,
          onChanged: (_) => setState(() {}),
          style: Ht.serif(16, italic: true, weight: 380, opsz: 16, height: 1.45),
          decoration: InputDecoration(
            hintText: l.composerPlaceholder,
            counterText: '',
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (manager)
            _SenderPicker(
              people: people,
              value: who,
              onChanged: (v) => setState(() => sender = v),
            ),
          // When the sender needs more room, the actions move together.
          Wrap(spacing: 8, runSpacing: 8, children: [
            GhostPill(
              label: l.paste,
              icon: HIcon.paste,
              height: 40,
              onPressed: () async {
                final d = await Clipboard.getData(Clipboard.kTextPlain);
                if (d?.text != null) setState(() => text.text = d!.text!.trim());
              },
            ),
            PrimaryPill(
              label: l.send,
              height: 40,
              icon: HIcon.arrowRight,
              busy: st.busy('new'),
              onPressed: text.text.trim().isEmpty || who == null
                  ? null
                  : () async {
                      final sent = text.text;
                      final r = await ref.read(requestActionsProvider.notifier).submit(
                            text: sent,
                            employeeId: who,
                            source: fromShare ? RequestSource.share : (manager ? RequestSource.manager : RequestSource.app),
                          );
                      if (r != null && mounted) {
                        // Only what was sent is cleared: a next message typed
                        // while this one was being checked stays.
                        if (text.text == sent) {
                          FocusManager.instance.primaryFocus?.unfocus();
                          setState(() {
                            text.clear();
                            fromShare = false;
                            sender = null;
                          });
                        }
                        if (context.mounted) context.go('/talepler?id=${r.id}');
                      }
                    },
            ),
          ]),
        ]),
        if (st.busy('new') || (st.step != null && st.busyId != null && st.busyId != 'new' && st.step == 'check'))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(st.step == 'parse' ? l.parsing : l.checking, style: Ht.sans(13, color: Hc.muted)),
          ),
      ]),
    );
  }

  /// A WhatsApp forward often starts with "Name: message".
  String? _guessSender(String t) {
    final m = RegExp(r'^\s*(?:\[[^\]]*\]\s*)?([^\s:\[]+)\s*:').firstMatch(t);
    if (m == null) return null;
    return widget.club.byName(m.group(1))?.id;
  }
}

class _SenderPicker extends StatelessWidget {
  const _SenderPicker({required this.people, required this.value, required this.onChanged});
  final List<Employee> people;
  final String? value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cur = people.where((e) => e.id == value).firstOrNull;
    return PopupMenuButton<String>(
      tooltip: l.sender,
      // Let go of the text box first: otherwise the keyboard comes back
      // when the menu closes and covers the send button.
      onOpened: () => FocusManager.instance.primaryFocus?.unfocus(),
      onSelected: onChanged,
      itemBuilder: (_) => [for (final e in people) PopupMenuItem(value: e.id, child: Text(e.name, style: Ht.sans(14.5)))],
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: cur == null ? Hc.sunTint : const Color(0xFFF7F1E7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cur == null ? Hc.sun : Hc.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const HIconView(HIcon.user, size: 16),
          const SizedBox(width: 8),
          Flexible(
            child: Text(cur == null ? l.pickSender : l.senderIs(cur.name),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: Ht.sans(13.5, weight: 600)),
          ),
        ]),
      ),
    );
  }
}

bool _withinRequestClock(Club club, DateTime now, DateTime timestamp) =>
    !timestamp.isAfter(now) && club.config.inSeason(dateOnly(timestamp.toLocal()));

/// The detail of one request: understood fields, check, diff, explanation
/// and the decision buttons for whoever decides next.
class RequestDetail extends ConsumerWidget {
  const RequestDetail({super.key, required this.request, required this.club, this.compact = false});
  final ShiftRequest request;
  final Club club;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final s = ref.watch(authProvider);
    if (s == null) return const SizedBox.shrink();
    final st = ref.watch(requestActionsProvider);
    final act = ref.read(requestActionsProvider.notifier);
    final r = request;
    final a = club.byId(r.employeeId);
    final b = club.byId(r.counterpartId);
    final p = r.parsed;
    final needsClarification = r.open && r.needsClarification;
    final c = needsClarification ? null : r.check;
    final busy = st.busy(r.id);
    final manager = s.isManager;
    final isCounterpart = !manager && r.counterpartId == s.employeeId;
    final pad = compact ? 20.0 : 32.0;
    final turnedDown = r.status == RequestStatus.rejected || r.status == RequestStatus.counterpartDeclined;
    final approved = r.status == RequestStatus.approved;
    final needsDate = p == null || p.resolvedDates.isEmpty;
    final now = ref.watch(clockProvider);
    final decidedAt = r.decidedAt;
    final heading = [
      statusName(l, r, viewer: s.employeeId),
      sourceName(l, r.source),
      if (_withinRequestClock(club, now, r.created)) dmHm(context, r.created),
    ].join(' · ');

    final decision = <Widget>[];
    if (r.open) {
      if (isCounterpart && r.awaitingCounterpart) {
        decision.addAll([
          GhostPill(label: l.decline, height: 48, expand: true, onPressed: busy ? null : () => act.counterpartAnswer(r, false)),
          GoldPill(label: l.acceptSwap, busy: busy && st.step == 'accept', onPressed: busy ? null : () => act.counterpartAnswer(r, true)),
        ]);
      } else if (manager) {
        decision.addAll([
          GhostPill(label: l.reject, height: 48, expand: true, onPressed: busy ? null : () => act.reject(r)),
          if (!needsClarification)
            GoldPill(
              label: r.awaitingCounterpart ? l.waitingCounterpart : l.approveAndApply,
              busy: busy && st.step == 'approve',
              onPressed: !busy && c != null && c.violations.isEmpty && !r.awaitingCounterpart ? () => act.approve(r) : null,
            ),
        ]);
      }
    }

    return PaperCard(
      clip: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // header on navy, like the plan page's request card
        Container(
          color: Hc.navyDeep,
          padding: EdgeInsets.fromLTRB(pad, pad - 4, pad, pad - 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(upperTr(heading),
                style: Ht.mono(11, spacing: .14, color: Hc.sunPale, height: 1.5)),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: a?.name ?? '?'),
                if (b != null) ...[
                  TextSpan(text: ' & ', style: Ht.serif(compact ? 34 : 44, italic: true, weight: 340, color: Hc.sunPale)),
                  TextSpan(text: b.name),
                ],
              ]),
              style: Ht.serif(compact ? 34 : 44, weight: 420, color: const Color(0xFFF5EFE4), height: 1, spacing: -1),
            ),
            const SizedBox(height: 8),
            Text(requestMeta(l, r), style: Ht.sans(14, color: const Color(0xFFC9D3DE))),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: const BoxDecoration(
                color: Color(0x12FFFFFF),
                borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(4), topRight: Radius.circular(16), bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16)),
              ),
              child: Text('“${r.rawText}”', style: Ht.serif(17, italic: true, weight: 380, color: const Color(0xFFEDE6DA), height: 1.45, opsz: 18)),
            ),
            const SizedBox(height: 18),
            StepRail(done: requestSteps(r), labels: [l.stepUnderstand, l.stepSolve, l.stepCheck, l.stepExplain]),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(pad, 24, pad, pad),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (busy)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(children: [
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 10),
                  Text(switch (st.step) {
                    'parse' => l.parsing,
                    'check' => l.checking,
                    'approve' => l.approving,
                    _ => l.working,
                  }, style: Ht.sans(14, color: Hc.muted)),
                ]),
              ),
            _SectionTitle(l.understood, trailing: p == null ? null : l.confidence((p.confidence * 100).round())),
            const SizedBox(height: 10),
            if (p == null)
              Row(children: [
                Expanded(child: Text(l.notParsedYet, style: Ht.sans(14, color: Hc.muted))),
                if (manager) GhostPill(label: l.parseNow, height: 40, onPressed: busy ? null : () => act.parse(r)),
              ])
            else ...[
              if (p.needsClarification && p.clarificationQuestion != null)
                Padding(padding: const EdgeInsets.only(bottom: 10), child: Notice(l.clarify(p.clarificationQuestion!))),
              _ParsedEditor(request: r, club: club, editable: manager && r.open && !busy),
            ],
            const SizedBox(height: 26),
            _SectionTitle(switch (r.status) {
              RequestStatus.approved => c?.diff.isNotEmpty == true ? l.approvedChange : l.statusApproved,
              RequestStatus.rejected || RequestStatus.counterpartDeclined => l.requestedChange,
              _ => l.checkAndChange,
            }),
            const SizedBox(height: 10),
            if (c == null)
              Row(children: [
                Expanded(
                  child: Text(
                    needsDate
                        ? (manager ? l.checkNeedsDate : l.checkNeedsDateEmployee)
                        : (needsClarification ? l.checkNeedsClarification : l.checkNotYet),
                    style: Ht.sans(14, color: Hc.muted),
                  ),
                ),
                if (manager && r.open && !needsClarification && p != null && p.resolvedDates.isNotEmpty)
                  GhostPill(label: l.checkNow, height: 40, onPressed: busy ? null : () => act.recheck(r)),
              ])
            else ...[
              if (turnedDown)
                // Nothing of a refused request reaches the plan; the cells
                // below stay as a record of what was asked.
                NotePanel(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Text(c.diff.isEmpty ? l.turnedDownNoChange : l.turnedDownNotApplied,
                      style: Ht.sans(14, color: Hc.ink2, height: 1.4)),
                )
              else if (c.violations.isEmpty)
                Notice(
                  c.diff.isEmpty ? l.checkNoChange : (approved ? l.approvedCleanN(c.diff.length) : l.checkCleanN(c.diff.length)),
                  error: false,
                )
              else
                for (final v in c.violations) Padding(padding: const EdgeInsets.only(bottom: 6), child: Notice(v.message)),
              if (c.diff.isNotEmpty) ...[
                const SizedBox(height: 12),
                for (final d in c.diff)
                  _DiffLine(d: d, club: club, compact: compact, sick: isSickLeave(r) && d.employee == a?.name),
              ],
              if (c.plan == null && c.diff.isEmpty && p != null && p.resolvedDates.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text(l.noPlanThatWeek, style: Ht.sans(13, color: Hc.muted))),
            ],
            if ((r.explanation ?? '').isNotEmpty && !turnedDown && !needsClarification) ...[
              const SizedBox(height: 26),
              _SectionTitle(approved ? l.originalProposal : l.explanation),
              const SizedBox(height: 10),
              NotePanel(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Text(r.explanation!, style: Ht.serif(17, italic: true, weight: 380, height: 1.45, opsz: 24)),
              ),
            ],
            if (decision.isNotEmpty) ...[
              const SizedBox(height: 26),
              Row(children: [
                for (final (i, w) in decision.indexed) ...[
                  if (i > 0) const SizedBox(width: 10),
                  // On a phone the deciding button gets the room its label
                  // needs to stay on one line.
                  Expanded(flex: compact && i > 0 ? 2 : 1, child: w),
                ],
              ]),
            ],
            if (decidedAt != null && _withinRequestClock(club, now, decidedAt))
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Text(l.decidedAt(statusName(l, r, viewer: s.employeeId), dmHm(context, decidedAt)),
                    style: Ht.mono(11, spacing: .08)),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.trailing});
  final String text;
  final String? trailing;
  @override
  Widget build(BuildContext context) => Row(children: [
        Text(upperTr(text), style: Ht.mono(11, weight: 600, spacing: .16, color: Hc.ink2)),
        const SizedBox(width: 12),
        const Expanded(child: Divider(height: 1, color: Hc.line)),
        if (trailing != null) ...[const SizedBox(width: 12), Text(trailing!, style: Ht.sans(12.5, color: Hc.muted))],
      ]);
}

class _DiffLine extends StatelessWidget {
  const _DiffLine({required this.d, required this.club, required this.compact, this.sick = false});
  final DiffRow d;
  final Club club;
  final bool compact;

  /// The row's leave cell is the requester's own sick leave.
  final bool sick;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    Shift sh(String code) => Shift.parse(code.split('/').first);
    final from = sh(d.from), to = sh(d.to);
    if (compact) {
      // A phone has no room for both cells side by side with their position
      // names: before on one line, after on the next.
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: d.employee, style: Ht.sans(14.5, weight: 650)),
            TextSpan(text: '  ${dayLong(l)[d.day.clamp(0, 6)]}', style: Ht.sans(12.5, color: Hc.muted)),
          ])),
          const SizedBox(height: 8),
          ShiftChip(shift: from, label: diffCell(l, club.config, d.from), height: 30, fontSize: 12.5),
          const SizedBox(height: 6),
          Row(children: [
            const SizedBox(width: 6),
            const HIconView(HIcon.arrowRight, size: 16, color: Hc.muted),
            const SizedBox(width: 8),
            Expanded(child: ShiftChip(shift: to, label: diffCell(l, club.config, d.to, sick: sick), height: 30, fontSize: 12.5, changed: true)),
          ]),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Hc.line2))),
      child: Row(children: [
        SizedBox(
          width: compact ? 82 : 130,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.employee, style: Ht.sans(14.5, weight: 650)),
            Text(dayLong(l)[d.day.clamp(0, 6)], style: Ht.sans(12, color: Hc.muted)),
          ]),
        ),
        Expanded(child: ShiftChip(shift: from, label: diffCell(l, club.config, d.from), height: 30, fontSize: 12)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: HIconView(HIcon.arrowRight, size: 16, color: Hc.muted)),
        Expanded(child: ShiftChip(shift: to, label: diffCell(l, club.config, d.to, sick: sick), height: 30, fontSize: 12, changed: true)),
      ]),
    );
  }
}

/// The understood fields; the manager can correct them and check again.
class _ParsedEditor extends ConsumerWidget {
  const _ParsedEditor({required this.request, required this.club, required this.editable});
  final ShiftRequest request;
  final Club club;
  final bool editable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = L10n.of(context);
    final p = request.parsed!;
    final act = ref.read(requestActionsProvider.notifier);
    void update(ParsedRequest next) => act.updateParsed(request, next);
    final week = ref.watch(activeWeekProvider);
    final date = p.resolvedDates.firstOrNull;

    Widget field(String label, Widget value) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(width: 110, child: Text(label, style: Ht.sans(13.5, color: Hc.muted))),
            Expanded(child: Align(alignment: Alignment.centerLeft, child: value)),
          ]),
        );

    Widget pick<T>(String text, List<(T, String)> items, ValueChanged<T> on) {
      final chip = Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F1E7),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: editable ? Hc.line : Colors.transparent),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(text, style: Ht.sans(14, weight: 600)),
          if (editable) ...[const SizedBox(width: 6), const HIconView(HIcon.edit, size: 13, color: Hc.muted)],
        ]),
      );
      if (!editable) return chip;
      return PopupMenuButton<T>(
        tooltip: l.change,
        onSelected: on,
        itemBuilder: (_) => [for (final (v, t) in items) PopupMenuItem<T>(value: v, child: Text(t, style: Ht.sans(14)))],
        child: chip,
      );
    }

    final base = date != null ? mondayOf(date) : (week ?? mondayOf(DateTime.now()));
    return Column(children: [
      field(l.fieldIntent, pick<ReqIntent>(intentName(l, p.intent), [for (final i in ReqIntent.values) (i, intentName(l, i))], (v) => update(p.copyWith(intent: v)))),
      field(l.fieldEmployee, pick<String>(p.employee ?? '-', [for (final e in club.planned) (e.name, e.name)], (v) => update(p.copyWith(employee: v)))),
      if (p.intent == ReqIntent.swap)
        field(l.fieldCounterpart,
            pick<String>(p.counterpart ?? '-', [for (final e in club.planned) (e.name, e.name)], (v) => update(p.copyWith(counterpart: v)))),
      field(
        l.fieldDate,
        pick<int>(
          date == null ? '-' : '${dayLong(l)[date.weekday - 1]} ${date.day} ${monthName(context, date)}',
          [for (var i = 0; i < 14; i++) (i, '${dayLong(l)[i % 7]} ${base.add(Duration(days: i)).day} ${monthName(context, base.add(Duration(days: i)))}')],
          (i) => update(p.copyWith(resolvedDates: [base.add(Duration(days: i))])),
        ),
      ),
      field(
        l.fieldShift,
        pick<String>(
          p.shift == null ? l.shiftFromPlan : shiftWord(l, p.shift),
          [('MORNING', l.morningLower), ('EVENING', l.eveningLower), ('ALL', l.allDayLower)],
          (v) => update(p.copyWith(shift: v)),
        ),
      ),
      if (p.reason != null || editable)
        field(
          l.fieldReason,
          pick<String>(
            reasonName(l, p.reason),
            [('sick', l.reasonSick), ('family', l.reasonFamily), ('personal', l.reasonPersonal), ('other', l.reasonOther)],
            (v) => update(p.copyWith(reason: v)),
          ),
        ),
      if (editable && p.needsClarification)
        Align(
          alignment: Alignment.centerLeft,
          child: PrimaryPill(
            label: l.confirmClarification,
            height: 42,
            onPressed: RequestActions.canConfirmClarification(p, club)
                ? () => update(p.copyWith(clearClarification: true))
                : null,
          ),
        ),
    ]);
  }
}
