import 'package:flutter/material.dart';

import '../../../../core/theme/tokens.dart';
import '../../../../core/widgets/hasir.dart';
import '../../../../core/widgets/hicons.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/plan.dart';

/// A leave cell reads "İzin"; "Rapor" only when it is the person's own sick
/// leave ([sick]).
String shiftName(L10n l, Shift s, {bool sick = false}) => switch (s) {
      Shift.morning => l.shiftMorning,
      Shift.evening => l.shiftEvening,
      Shift.night => l.shiftNight,
      Shift.off => l.shiftOff,
      Shift.leave => sick ? l.shiftSick : l.shiftLeave,
    };

/// The roster's shift pill: gold morning, blue evening, navy night, hatched
/// rest day, terracotta-hatched leave (web.html .sh).
class ShiftChip extends StatelessWidget {
  const ShiftChip({
    super.key,
    required this.shift,
    this.label,
    this.height = 30,
    this.flagged = false,
    this.overtime = 0,
    this.changed = false,
    this.fontSize = 13,
  });

  final Shift shift;
  final String? label;
  final double height;
  final bool flagged;
  final int overtime;
  final bool changed;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final text = label ?? shiftName(l, shift);
    final (Gradient? g, Color fg, Color edge) = switch (shift) {
      Shift.morning => (
          const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFBEDC6), Color(0xFFF6E0A6)]),
          Hc.sunInk,
          const Color(0x1AA06E0A)
        ),
      Shift.evening => (
          const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE7EEF6), Color(0xFFD8E3F0)]),
          Hc.eveInk,
          const Color(0x14173E63)
        ),
      Shift.night => (
          const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF1E3E5E), Hc.navyDeep]),
          const Color(0xFFF3C877),
          const Color(0x33000000)
        ),
      Shift.off => (null, Hc.offInk, const Color(0x29967D5A)),
      Shift.leave => (null, Hc.terraInk, const Color(0x40B4521C)),
    };
    final icon = switch (shift) {
      Shift.morning => HIcon.sun,
      Shift.evening => HIcon.moon,
      Shift.night => HIcon.night,
      _ => null,
    };
    Widget chip = Container(
      height: height,
      decoration: BoxDecoration(
        gradient: g,
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: flagged ? Hc.terra : (changed ? Hc.sea : edge), width: flagged || changed ? 1.6 : 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: Stack(children: [
          if (shift == Shift.off || shift == Shift.leave)
            Positioned.fill(
              child: CustomPaint(
                painter: HatchPainter(shift == Shift.leave ? const Color(0x2EB4521C) : const Color(0x21967D5A)),
              ),
            ),
          // A narrow chip (the week grid in a small window) keeps the word
          // and gives up the icon; a short word then shrinks a little
          // rather than being cut ("Mo…"). Long position names still end
          // in an ellipsis.
          LayoutBuilder(builder: (context, box) {
            final tight = box.maxWidth < 86;
            final row = Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null && !tight) ...[
                HIconView(icon, size: fontSize, color: fg, stroke: 2.4),
                SizedBox(width: fontSize * .42),
              ],
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Ht.sans(fontSize, weight: shift.works ? 650 : 550, color: fg),
                ),
              ),
              if (overtime > 0) ...[
                const SizedBox(width: 4),
                Text('+$overtime', style: Ht.sans(fontSize * .85, weight: 750, color: Hc.terra)),
              ],
            ]);
            return Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: tight ? 5 : 6),
                child: text.length <= 10 ? FittedBox(fit: BoxFit.scaleDown, child: row) : row,
              ),
            );
          }),
        ]),
      ),
    );
    if (flagged) {
      chip = Stack(clipBehavior: Clip.none, children: [
        chip,
        Positioned(
          right: -3,
          top: -4,
          child: Container(
            width: 14,
            height: 14,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Hc.terra, shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Hc.paper, spreadRadius: 1.5)]),
            child: Text('!', style: Ht.sans(10, weight: 800, color: Colors.white, height: 1)),
          ),
        ),
      ]);
    }
    return chip;
  }
}

/// Legend chip (web.html .chip-l).
class LegendChip extends StatelessWidget {
  const LegendChip({super.key, required this.shift, required this.text});
  final Shift shift;
  final String text;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (shift) {
      Shift.morning => (const Color(0xFFFBEDC6), Hc.sunInk),
      Shift.evening => (const Color(0xFFE3EBF5), Hc.eveInk),
      Shift.leave => (Colors.transparent, Hc.terraInk),
      _ => (Colors.transparent, Hc.offInk),
    };
    final icon = switch (shift) {
      Shift.morning => HIcon.sun,
      Shift.evening => HIcon.moon,
      _ => null,
    };
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: shift.works ? null : Border.all(color: shift == Shift.leave ? const Color(0x40B4521C) : const Color(0x29967D5A)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(children: [
          if (!shift.works)
            Positioned.fill(
              child: CustomPaint(
                  painter: HatchPainter(shift == Shift.leave ? const Color(0x2EB4521C) : const Color(0x21967D5A))),
            ),
          Padding(
            padding: EdgeInsets.only(left: icon == null ? 12 : 10, right: 12),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[HIconView(icon, size: 15, color: fg, stroke: 2.2), const SizedBox(width: 7)],
              Center(child: Text(text, style: Ht.sans(13, weight: 650, color: fg))),
            ]),
          ),
        ]),
      ),
    );
  }
}
