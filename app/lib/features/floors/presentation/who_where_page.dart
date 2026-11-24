import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/shell.dart';
import '../../../core/data/providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/diorama.dart';
import '../../../core/widgets/hasir.dart';
import '../../../core/widgets/hicons.dart';
import '../../../l10n/app_localizations.dart';
import '../../club/domain/club.dart';
import '../../schedule/domain/coverage.dart';
import '../../schedule/domain/plan.dart';
import '../../schedule/presentation/plan_view.dart';
import '../../schedule/presentation/widgets/cell_editor.dart' show floorName;
import 'hour_slider.dart';

/// Screen 3: who is on which floor at a given hour (design/site/m.html).
class WhoWherePage extends ConsumerStatefulWidget {
  const WhoWherePage({super.key});
  @override
  ConsumerState<WhoWherePage> createState() => _WhoWherePageState();
}

class _WhoWherePageState extends ConsumerState<WhoWherePage> {
  int? day;
  int? minute;
  Floor floor = Floor.mid;

  @override
  Widget build(BuildContext context) {
    final manager = ref.watch(authProvider)?.isManager ?? false;
    final view = manager ? ref.watch(planViewProvider) : ref.watch(publishedViewProvider);
    final l = L10n.of(context);
    if (view == null) {
      return PageFrame(location: '/kim-nerede', hero: HeroMessage(text: l.noPublishedPlan), children: const []);
    }
    final (fd, fm) = view.focus;
    final d = day ?? fd;
    final m = (minute ?? fm).clamp(HourSlider.lo, HourSlider.hi);
    final snap = FloorSnapshot(view, d, m);
    void setDay(int v) => setState(() => day = v.clamp(0, 6));
    void setMinute(int v) => setState(() => minute = v);
    void setFloor(Floor f) => setState(() => floor = f);
    if (isWide(context)) {
      return _Desktop(view: view, snap: snap, floor: floor, setDay: setDay, setMinute: setMinute, setFloor: setFloor);
    }
    return _Phone(view: view, snap: snap, floor: floor, setDay: setDay, setMinute: setMinute, setFloor: setFloor);
  }
}

/// The floors at one moment.
class FloorSnapshot {
  FloorSnapshot(this.view, this.day, this.minute)
      : slot = (Coverage.slotOf(minute) ?? (minute < ClubConfig.firstSlotMinute ? 0 : ClubConfig.slotCount - 1)) {
    if (night) {
      onDuty = view.coverage.nightCrew(day);
      gaps = const [];
    } else {
      onDuty = view.coverage.onDuty(day, slot);
      gaps = view.coverage.gaps(day, slot);
    }
  }
  final PlanView view;
  final int day;
  final int minute;
  final int slot;
  late final List<OnDuty> onDuty;
  late final List<Gap> gaps;

  bool get peak => minute >= 13 * 60 + 30 && minute < 16 * 60 + 30;
  bool get night => minute >= Coverage.nightStart;
  List<OnDuty> on(Floor f) => [for (final o in onDuty) if (o.floor == f) o]
    ..sort((a, b) => a.owner != b.owner
        ? (a.owner ? -1 : 1)
        : a.shift != b.shift
            ? a.shift.index - b.shift.index
            : a.position.compareTo(b.position));
  List<Gap> gapsOn(Floor f) => [for (final g in gaps) if (g.floor == f) g];
  bool get ownerAtRegister => !night && onDuty.any((o) => o.owner);
  DateTime get date => view.plan.day(day);
}

String floorPlaces(L10n l, Floor f) => switch (f) {
      Floor.up => l.floorUpPlaces,
      Floor.mid => l.floorMidPlaces,
      Floor.low => l.floorLowPlaces,
    };

String momentWord(L10n l, FloorSnapshot s) {
  if (s.night) return l.momentNight;
  if (s.peak) return l.momentPeak;
  return s.minute < 13 * 60 + 30 ? l.momentMorning : l.momentEvening;
}

String momentNote(L10n l, FloorSnapshot s) {
  if (s.night) return s.onDuty.any((o) => o.owner) ? l.ownerSleepsOnSite : l.momentNightNote;
  if (s.peak) return l.momentPeakNote;
  return s.minute < 13 * 60 + 30 ? l.momentMorningNote : l.momentEveningNote;
}

class _DayArrows extends StatelessWidget {
  const _DayArrows({required this.day, required this.setDay, this.size = 30});
  final int day;
  final ValueChanged<int> setDay;
  final double size;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Opacity(opacity: day > 0 ? 1 : .35, child: RoundIconButton(HIcon.chevronLeft, size: size, tooltip: l.prevDay, onTap: day > 0 ? () => setDay(day - 1) : null)),
      const SizedBox(width: 6),
      Opacity(opacity: day < 6 ? 1 : .35, child: RoundIconButton(HIcon.chevronRight, size: size, tooltip: l.nextDay, onTap: day < 6 ? () => setDay(day + 1) : null)),
    ]);
  }
}

class _Alerts extends StatelessWidget {
  const _Alerts({required this.snap, this.size = 12.5});
  final FloorSnapshot snap;
  final double size;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cfg = snap.view.club.config;
    final gaps = snap.gaps;
    if (snap.night) {
      final owner = snap.onDuty.any((o) => o.owner);
      return Row(children: [
        HIconView(HIcon.night, size: size + 2.5, color: owner ? Hc.terra : Hc.navy),
        const SizedBox(width: 6),
        Text(owner ? l.ownerSleepsOnSite : l.nightWatch, style: Ht.sans(size, weight: 700, color: owner ? Hc.terraInk : Hc.navy)),
      ]);
    }
    if (gaps.isEmpty && !snap.ownerAtRegister) {
      return Row(children: [
        HIconView(HIcon.check, size: size + 2.5, color: Hc.ok, stroke: 2.2),
        const SizedBox(width: 6),
        Text(l.allPositionsFilled, style: Ht.sans(size, weight: 700, color: Hc.ok)),
      ]);
    }
    return Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (gaps.isNotEmpty)
        Row(mainAxisSize: MainAxisSize.min, children: [
          HIconView(HIcon.alert, size: size + 2.5, color: Hc.terraInk, stroke: 2),
          const SizedBox(width: 6),
          Text(l.openCount(gaps.fold(0, (s, g) => s + g.missing)), style: Ht.sans(size, weight: 700, color: Hc.terraInk)),
          const SizedBox(width: 2),
        ]),
      for (final g in gaps)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Hc.terraTint, borderRadius: BorderRadius.circular(12)),
          child: Text(
            '${cfg.label(g.position)} · ${g.shift == Shift.morning ? l.morningLower : l.eveningLower}${g.missing > 1 ? ' ×${g.missing}' : ''}',
            style: Ht.sans(size, weight: 600, color: Hc.terraInk),
          ),
        ),
      if (snap.ownerAtRegister)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Hc.ownerA, Hc.ownerB]),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(l.ownerAtRegisterNow, style: Ht.sans(size, weight: 650, color: Colors.white)),
        ),
    ]);
  }
}

/// One person on the floor (m.html .p).
class PersonChip extends StatelessWidget {
  const PersonChip({super.key, required this.o, required this.config});
  final OnDuty o;
  final ClubConfig config;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final (bg, fg) = o.owner
        ? (Hc.terra, Colors.white)
        : o.shift == Shift.morning
            ? (Hc.sun, Hc.ink)
            : o.shift == Shift.night
                ? (Hc.navyDeep, Hc.sunPale)
                : (Hc.eveDot, Colors.white);
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 11, 4),
      decoration: BoxDecoration(
        color: o.owner ? Hc.terraTint : const Color(0xFFF7F1E7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: o.owner ? Hc.terra : const Color(0x12503C1E), width: o.owner ? 1.4 : 1),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: Text(o.employee.initial, style: Ht.sans(12, weight: 750, color: fg)),
        ),
        const SizedBox(width: 7),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('${o.employee.name}${o.employee.isKey ? ' ★' : ''}', style: Ht.sans(13, weight: 700, height: 1.12)),
          Text(o.owner ? (o.shift == Shift.night ? l.ownerOnSite : l.ownerRegister) : (o.shift == Shift.night ? l.nightWatch : config.label(o.position)), style: Ht.sans(11, color: o.owner ? Hc.terraInk : Hc.muted, height: 1.12)),
        ]),
      ]),
    );
  }
}

class GapChip extends StatelessWidget {
  const GapChip({super.key, required this.g, required this.config});
  final Gap g;
  final ClubConfig config;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 11, 4),
      decoration: BoxDecoration(
        color: Hc.terraTint.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Hc.terra, width: 1.2),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Hc.terra, width: 1.4)),
          child: Text('?', style: Ht.sans(12.5, weight: 750, color: Hc.terra)),
        ),
        const SizedBox(width: 7),
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(l.missing, style: Ht.sans(13, weight: 700, color: Hc.terraInk, height: 1.12)),
          Text('${config.label(g.position)}${g.missing > 1 ? ' ×${g.missing}' : ''}',
              style: Ht.sans(11, color: Hc.terraInk, height: 1.12)),
        ]),
      ]),
    );
  }
}

List<FloorTag> _tags(L10n l, FloorSnapshot s, Floor selected, ValueChanged<Floor> setFloor, {required bool compact, double scale = 1}) {
  // A shrunk model brings the anchors together; the tags spread to stay apart.
  final lift = 70 * (1 - scale);
  FloorTag t(String anchor, Floor f, String label, Offset off) => FloorTag(
        anchor,
        label,
        s.on(f).length,
        off,
        selected: f == selected,
        alert: s.gapsOn(f).isNotEmpty,
        onTap: () => setFloor(f),
      );
  return compact
      ? [
          t('up', Floor.up, l.floorUp, Offset(70, -8 - lift)),
          t('mid', Floor.mid, l.floorMid, const Offset(40, -30)),
          t('low', Floor.low, l.floorLow, Offset(-8, 42 + lift / 2)),
        ]
      : [
          t('up', Floor.up, l.floorUp, const Offset(96, -6)),
          t('mid', Floor.mid, l.floorMid, const Offset(64, -40)),
          t('low', Floor.low, l.floorLow, const Offset(14, 52)),
        ];
}

class _TimeCard extends StatelessWidget {
  const _TimeCard({required this.snap, required this.setMinute, this.compact = false});
  final FloorSnapshot snap;
  final ValueChanged<int> setMinute;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 18 : 28, compact ? 16 : 24, compact ? 18 : 28, compact ? 14 : 20),
      decoration: BoxDecoration(
        color: Hc.surface,
        borderRadius: BorderRadius.circular(compact ? 26 : 30),
        boxShadow: const [
          BoxShadow(color: Color(0x14503C1E), spreadRadius: 1),
          BoxShadow(color: Color(0x99462D0F), offset: Offset(0, 24), blurRadius: 40, spreadRadius: -28),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text.rich(TextSpan(children: [
            TextSpan(text: hmMinutes(snap.minute)),
            TextSpan(
              text: ' ${momentWord(l, snap)}',
              style: Ht.serif(compact ? 22 : 28, italic: true, weight: 340, color: Hc.muted),
            ),
          ]), style: Ht.serif(compact ? 50 : 64, weight: 400, height: .9, spacing: compact ? -1.5 : -2)),
          const Spacer(),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(l.peopleOnSite(snap.onDuty.where((o) => !o.owner).length), style: Ht.sans(compact ? 15 : 17, weight: 700)),
            Text(momentNote(l, snap), style: Ht.sans(compact ? 12.5 : 13.5, color: Hc.muted)),
          ]),
        ]),
        SizedBox(height: compact ? 14 : 18),
        HourSlider(minute: snap.minute, onChanged: setMinute),
        SizedBox(height: compact ? 12 : 16),
        Container(height: 1, color: Hc.line2),
        SizedBox(height: compact ? 10 : 14),
        _Alerts(snap: snap, size: compact ? 12.5 : 13.5),
      ]),
    );
  }
}

class _Phone extends StatelessWidget {
  const _Phone({required this.view, required this.snap, required this.floor, required this.setDay, required this.setMinute, required this.setFloor});
  final PlanView view;
  final FloorSnapshot snap;
  final Floor floor;
  final ValueChanged<int> setDay;
  final ValueChanged<int> setMinute;
  final ValueChanged<Floor> setFloor;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final pad = MediaQuery.paddingOf(context);
    final size = MediaQuery.sizeOf(context);
    final date = snap.date;
    final cfg = view.club.config;
    // Collapsed sheet: its title shows above the tab bar (16 + 66 + inset).
    final sheetPx = 160 + pad.bottom;
    final sheetMin = sheetPx / size.height;
    // The model shrinks on short screens so the time card and the open
    // positions stay above the collapsed sheet.
    final chips = snap.gaps.length + (snap.ownerAtRegister ? 1 : 0);
    final alertsH = chips == 0 ? 24.0 : 36.0 * ((chips + 1) / 3).ceil();
    final stageH = (size.height - sheetPx - pad.top - 392 - alertsH).clamp(150.0, 306.0);
    final s = stageH / 306;
    return Stack(children: [
      ListView(
        padding: EdgeInsets.only(bottom: sheetPx + 16),
        children: [
          Masthead(
            clip: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: pad.top + 16),
              const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: PhoneHeader(location: '/kim-nerede')),
              const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: upperTr('${dayLong(l)[snap.day]} ${date.day}'), style: Ht.mono(11, weight: 600, spacing: .18, color: Hc.terra)),
                    TextSpan(
                        text: '  ${upperTr(monthName(context, date))} · ${upperTr(l.peopleOnSite(snap.onDuty.where((o) => !o.owner).length))}',
                        style: Ht.mono(11, spacing: .18)),
                  ])),
                ),
              ),
              _DayArrows(day: snap.day, setDay: setDay, size: 30),
            ]),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${l.whoA} '),
              TextSpan(text: l.whoB, style: Ht.serif(46, italic: true, weight: 340, color: Hc.navy, spacing: -1.4)),
            ]), style: Ht.serif(46, weight: 380, height: .95, spacing: -1.4)),
          ),
          SizedBox(
            height: stageH,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(right: -70 * s, top: -36 * s, child: WickerDisc(size: 330 * s)),
              Positioned.fill(
                child: DioramaScene(
                  image: 'assets/img/diorama.png',
                  anchors: 'assets/img/diorama.json',
                  naturalWidth: 1170,
                  imageLeft: -30 * s,
                  imageWidth: 430 * s,
                  imageTop: -34 * s,
                  compact: true,
                  tags: _tags(l, snap, floor, setFloor, compact: true, scale: s),
                ),
              ),
            ]),
          ),
              const SizedBox(height: 14),
            ]),
          ),
          const SizedBox(height: 14),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: _TimeCard(snap: snap, setMinute: setMinute, compact: true)),
        ],
      ),
      _FloorSheet(snap: snap, floor: floor, setFloor: setFloor, config: cfg, minSize: sheetMin),
    ]);
  }
}

/// The selected floor's people, in a sheet that rests above the tab bar.
///
/// Collapsed, it shows its handle and title only: the chips and the floor
/// selector would otherwise show half-cut around the floating tab bar, so
/// they fade in as the sheet is pulled (or its title tapped) open.
class _FloorSheet extends StatefulWidget {
  const _FloorSheet({required this.snap, required this.floor, required this.setFloor, required this.config, required this.minSize});
  final FloorSnapshot snap;
  final Floor floor;
  final ValueChanged<Floor> setFloor;
  final ClubConfig config;
  final double minSize;
  @override
  State<_FloorSheet> createState() => _FloorSheetState();
}

class _FloorSheetState extends State<_FloorSheet> {
  static const _maxSize = .82;
  final _sheet = DraggableScrollableController();

  @override
  void dispose() {
    _sheet.dispose();
    super.dispose();
  }

  void _toggle() {
    if (!_sheet.isAttached) return;
    final open = _sheet.size > (widget.minSize + _maxSize) / 2;
    _sheet.animateTo(open ? widget.minSize : _maxSize, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final pad = MediaQuery.paddingOf(context);
    final floor = widget.floor;
    final ppl = widget.snap.on(floor);
    final gaps = widget.snap.gapsOn(floor);
    return DraggableScrollableSheet(
      controller: _sheet,
      initialChildSize: widget.minSize,
      minChildSize: widget.minSize,
      maxChildSize: _maxSize,
      snap: true,
      builder: (context, ctl) => Container(
        decoration: const BoxDecoration(
          color: Hc.paper,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
          boxShadow: [
            BoxShadow(color: Color(0x14503C1E), offset: Offset(0, -1)),
            BoxShadow(color: Color(0x80462D0F), offset: Offset(0, -24), blurRadius: 40, spreadRadius: -24),
          ],
        ),
        child: ListView(controller: ctl, padding: EdgeInsets.fromLTRB(18, 10, 18, 110 + pad.bottom), children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggle,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: const Color(0xFFE3D8C6), borderRadius: BorderRadius.circular(3)),
                ),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text(floorName(l, floor), style: Ht.serif(24, weight: 460, spacing: -.2, opsz: 48)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(floorPlaces(l, floor), maxLines: 1, overflow: TextOverflow.ellipsis, style: Ht.sans(12.5, color: Hc.muted)),
                ),
                Text('${ppl.length}', style: Ht.serif(24, weight: 420)),
              ]),
              const SizedBox(height: 10),
            ]),
          ),
          AnimatedBuilder(
            animation: _sheet,
            builder: (context, child) {
              final t = _sheet.isAttached ? ((_sheet.size - widget.minSize) / .1).clamp(0.0, 1.0) : 0.0;
              return IgnorePointer(ignoring: t == 0, child: Opacity(opacity: t, child: child));
            },
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final g in gaps) GapChip(g: g, config: widget.config),
                for (final o in ppl) PersonChip(o: o, config: widget.config),
              ]),
              const SizedBox(height: 18),
              SegPills<Floor>(
                items: [(Floor.up, l.floorUpShort), (Floor.mid, l.floorMidShort), (Floor.low, l.floorLowShort)],
                value: floor,
                onChanged: widget.setFloor,
                dark: true,
                expand: true,
                height: 38,
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Desktop extends StatelessWidget {
  const _Desktop({required this.view, required this.snap, required this.floor, required this.setDay, required this.setMinute, required this.setFloor});
  final PlanView view;
  final FloorSnapshot snap;
  final Floor floor;
  final ValueChanged<int> setDay;
  final ValueChanged<int> setMinute;
  final ValueChanged<Floor> setFloor;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final date = snap.date;
    final cfg = view.club.config;
    final total = snap.onDuty.where((o) => !o.owner).length;
    return PageFrame(
      location: '/kim-nerede',
      hero: Padding(
        padding: const EdgeInsets.only(top: 44),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Kicker(['${dayLong(l)[snap.day]} ${date.day}', monthName(context, date), l.peopleOnSite(total)]),
                const SizedBox(width: 16),
                _DayArrows(day: snap.day, setDay: setDay, size: 34),
              ]),
              const SizedBox(height: 22),
              Text.rich(TextSpan(children: [
                TextSpan(text: '${l.whoA}\n'),
                TextSpan(text: l.whoB, style: Ht.serif(118, italic: true, weight: 340, color: Hc.navy, height: .9, spacing: -4.1)),
              ]), style: Ht.serif(118, weight: 380, height: .9, spacing: -4.1)),
              const SizedBox(height: 26),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Text(l.whoLede, style: Ht.sans(19, color: Hc.ink2, height: 1.5)),
              ),
              const SizedBox(height: 28),
              _DayPills(view: view, day: snap.day, setDay: setDay),
              const SizedBox(height: 16),
              _TimeCard(snap: snap, setMinute: setMinute),
            ]),
          ),
          const SizedBox(width: 36),
          SizedBox(
            width: 660,
            height: 640,
            child: Stack(clipBehavior: Clip.none, children: [
              const Positioned.fill(child: WickerArch()),
              Positioned(
                left: 0,
                right: 0,
                top: 44,
                child: Column(children: [
                  Text(upperTr('${dayLong(l)[snap.day]} ${hmMinutes(snap.minute)}'),
                      style: Ht.mono(11.5, spacing: .2, color: const Color(0xE6FFF8EC))),
                  const SizedBox(height: 6),
                  Text(l.peopleOnFloors(total),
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
                  tags: _tags(l, snap, floor, setFloor, compact: false),
                ),
              ),
            ]),
          ),
        ]),
      ),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, f) in [Floor.up, Floor.mid, Floor.low].indexed) ...[
            if (i > 0) const SizedBox(width: 20),
            Expanded(
              child: _FloorCard(snap: snap, floor: f, selected: f == floor, onTap: () => setFloor(f), config: cfg),
            ),
          ],
        ]),
      ],
    );
  }
}

class _DayPills extends StatelessWidget {
  const _DayPills({required this.view, required this.day, required this.setDay});
  final PlanView view;
  final int day;
  final ValueChanged<int> setDay;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Row(children: [
      for (var i = 0; i < 7; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: Tap(
            onTap: () => setDay(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 58,
              decoration: BoxDecoration(
                color: i == day ? Hc.navyDeep : Hc.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: i == day ? Hc.navyDeep : (i == view.todayIndex ? Hc.sun : const Color(0x1214212F)),
                    width: i == view.todayIndex && i != day ? 1.6 : 1),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(upperTr(dayShort(l)[i]), style: Ht.mono(10.5, spacing: .12, color: i == day ? const Color(0xFFE9C27A) : Hc.muted)),
                Text('${view.plan.day(i).day}', style: Ht.serif(22, weight: 420, height: 1.1, color: i == day ? Hc.cream : Hc.ink)),
              ]),
            ),
          ),
        ),
      ],
    ]);
  }
}

class _FloorCard extends StatelessWidget {
  const _FloorCard({required this.snap, required this.floor, required this.selected, required this.onTap, required this.config});
  final FloorSnapshot snap;
  final Floor floor;
  final bool selected;
  final VoidCallback onTap;
  final ClubConfig config;
  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final ppl = snap.on(floor);
    final gaps = snap.gapsOn(floor);
    return Tap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
        decoration: BoxDecoration(
          color: Hc.paper,
          borderRadius: BorderRadius.circular(30),
          boxShadow: Hs.card,
          border: Border.all(color: selected ? Hc.navyDeep : Colors.transparent, width: 1.6),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(floorName(l, floor), style: Ht.serif(30, weight: 450, spacing: -.4, height: 1)),
                const SizedBox(height: 6),
                Text(floorPlaces(l, floor), style: Ht.sans(13, color: Hc.muted)),
              ]),
            ),
            Text('${ppl.length}', style: Ht.serif(44, weight: 420, height: 1, color: gaps.isEmpty ? Hc.ink : Hc.terra)),
          ]),
          const SizedBox(height: 16),
          Container(height: 1, color: Hc.line),
          const SizedBox(height: 16),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final g in gaps) GapChip(g: g, config: config),
            for (final o in ppl) PersonChip(o: o, config: config),
            if (ppl.isEmpty && gaps.isEmpty) Text(l.floorEmpty, style: Ht.sans(13.5, color: Hc.muted)),
          ]),
        ]),
      ),
    );
  }
}
