import 'package:flutter/material.dart';

import '../../../../core/data/backend.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/util/format.dart';
import '../../../../core/util/lang.dart';
import '../../../../core/widgets/hasir.dart';
import '../../../../core/widgets/hicons.dart';
import '../../../club/domain/club.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/plan.dart';
import 'shift_chip.dart';

/// Hand edit of one roster cell: shift, position, overtime. Returns the new
/// assignment, or null when cancelled.
Future<Assignment?> editCell(BuildContext context, Club club, Employee e, Assignment a, int day,
    {List<Violation> violations = const []}) {
  final wide = MediaQuery.sizeOf(context).width >= 700;
  final body = _CellEditor(club: club, employee: e, initial: a, day: day, violations: violations);
  if (wide) {
    return showDialog<Assignment>(
      context: context,
      barrierColor: const Color(0x5514212F),
      builder: (_) => Dialog(
        backgroundColor: Hc.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: body),
      ),
    );
  }
  return showModalBottomSheet<Assignment>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Hc.paper,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
    builder: (_) => SafeArea(child: body),
  );
}

class _CellEditor extends StatefulWidget {
  const _CellEditor({required this.club, required this.employee, required this.initial, required this.day, required this.violations});
  final Club club;
  final Employee employee;
  final Assignment initial;
  final int day;
  final List<Violation> violations;
  @override
  State<_CellEditor> createState() => _CellEditorState();
}

class _CellEditorState extends State<_CellEditor> {
  late Shift shift = widget.initial.shift;
  late String? position = widget.initial.position ?? widget.employee.mainPosition;
  late int ot = widget.initial.overtimeH;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final e = widget.employee;
    final date = widget.initial.date;
    final cfg = widget.club.config;
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(upperOf(context, '${dayLong(l)[widget.day]} ${date.day} ${monthName(context, date)}'),
            style: Ht.mono(11, spacing: .16)),
        const SizedBox(height: 6),
        Text.rich(TextSpan(children: [
          TextSpan(text: e.name, style: Ht.serif(30, weight: 450, height: 1)),
          TextSpan(text: '  ${cfg.label(e.primary)}', style: Ht.serif(20, italic: true, weight: 350, color: Hc.muted)),
        ])),
        if (widget.violations.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (final v in widget.violations)
            Padding(padding: const EdgeInsets.only(bottom: 6), child: Notice('${v.rule} · ${v.message}')),
        ],
        const SizedBox(height: 18),
        Text(l.editShift, style: Ht.sans(13, weight: 650, color: Hc.ink2)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in [Shift.morning, Shift.evening, if (e.isNightWatch || widget.initial.shift == Shift.night) Shift.night, Shift.off, Shift.leave])
            Tap(
              onTap: () => setState(() => shift = s),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                // wide enough for the English names ("Morning", "Approved leave")
                width: s.works ? 104 : (s == Shift.leave && AppLang.en ? 146 : 122),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: shift == s ? Hc.ink : Colors.transparent, width: 1.6),
                ),
                // Side by side the two kinds of "İzin" need their full names.
                child: ShiftChip(
                    shift: s, height: 32, label: s == Shift.off ? l.cellOffDay : (s == Shift.leave ? l.editLeave : null)),
              ),
            ),
        ]),
        if (shift.works) ...[
          const SizedBox(height: 18),
          Text(l.editPosition, style: Ht.sans(13, weight: 650, color: Hc.ink2)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in e.positions)
              Tap(
                onTap: () => setState(() => position = p),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: position == p ? Hc.navyDeep : const Color(0xFFF7F1E7),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    positionAndFloor(l, cfg, p, morning: shift == Shift.morning),
                    style: Ht.sans(13, weight: 600, color: position == p ? Hc.cream : Hc.ink),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: Text(l.editOvertime, style: Ht.sans(13, weight: 650, color: Hc.ink2))),
            SegPills<int>(
              items: [for (var i = 0; i <= cfg.otMaxDay; i++) (i, i == 0 ? '0' : '+$i ${l.hoursAbbr}')],
              value: ot,
              onChanged: (v) => setState(() => ot = v),
            ),
          ]),
        ],
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          GhostPill(label: l.cancel, height: 46, onPressed: () => Navigator.pop(context)),
          const SizedBox(width: 10),
          PrimaryPill(
            label: l.editApply,
            height: 46,
            icon: HIcon.check,
            onPressed: () => Navigator.pop(
              context,
              Assignment(
                employeeId: e.id,
                date: date,
                shift: shift,
                position: shift.works ? position : null,
                overtimeH: shift.works ? ot : 0,
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

String positionAndFloor(L10n l, ClubConfig cfg, String position, {required bool morning}) {
  final label = cfg.label(position);
  final floor = floorName(l, cfg.floorOf(position, morning: morning));
  final name = label.toLowerCase();
  final floorWords = floor.toLowerCase();
  // The waiter positions already name their floor in both languages.
  if (name.startsWith('$floorWords ') || name.startsWith('${floorWords.replaceAll(' ', '-')} ')) return label;
  return '$label · $floor';
}

String floorName(L10n l, Floor f) => switch (f) {
      Floor.up => l.floorUp,
      Floor.mid => l.floorMid,
      Floor.low => l.floorLow,
    };
