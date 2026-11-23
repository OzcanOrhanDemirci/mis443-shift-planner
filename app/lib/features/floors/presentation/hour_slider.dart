import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/tokens.dart';

/// 09:00-21:00 hour track with the 13:30-16:30 overlap band, in 30-minute
/// steps (m.html .track). Drag, tap or use the arrow keys.
class HourSlider extends StatelessWidget {
  const HourSlider({super.key, required this.minute, required this.onChanged});
  final int minute;
  final ValueChanged<int> onChanged;

  static const lo = 9 * 60;
  /// Up to 23:30 so the night watch (from 21:30) can be looked at.
  static const hi = 23 * 60 + 30;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      double x(int m) => (m - lo) / (hi - lo) * w;
      int toMinute(double dx) {
        final raw = lo + (dx / w).clamp(0, 1) * (hi - lo);
        return ((raw / 30).round() * 30).clamp(lo, hi);
      }

      final peakL = x(13 * 60 + 30), peakR = x(16 * 60 + 30), nightL = x(21 * 60 + 30);
      return Focus(
        onKeyEvent: (node, e) {
          if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
          if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
            onChanged((minute + 30).clamp(lo, hi));
            return KeyEventResult.handled;
          }
          if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
            onChanged((minute - 30).clamp(lo, hi));
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Semantics(
          slider: true,
          value: '${minute ~/ 60}:${(minute % 60).toString().padLeft(2, '0')}',
          child: Column(children: [
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => onChanged(toMinute(d.localPosition.dx)),
                onHorizontalDragUpdate: (d) => onChanged(toMinute(d.localPosition.dx)),
                child: SizedBox(
                  height: 40,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned(
                      left: peakL,
                      width: peakR - peakL,
                      top: 8,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x47E3A72B), Color(0x29E3A72B)]),
                          border: Border.all(color: const Color(0x73E3A72B)),
                        ),
                      ),
                    ),
                    Positioned(
                      left: nightL,
                      right: -6,
                      top: 8,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: const Color(0x1A173E63),
                          border: Border.all(color: const Color(0x33173E63)),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 12,
                      height: 16,
                      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.center, children: [
                        for (var h = 9; h <= 23; h++)
                          Container(
                            width: 1.5,
                            height: h % 3 == 0 ? 16 : 8,
                            decoration: BoxDecoration(
                              color: h % 3 == 0 ? const Color(0x7314212F) : const Color(0x4014212F),
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                      ]),
                    ),
                    Positioned(
                      left: 0,
                      width: x(minute),
                      top: 18,
                      height: 4,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(2),
                          gradient: const LinearGradient(colors: [Hc.navy, Hc.sea]),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 90),
                      left: x(minute) - 14,
                      top: 6,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: Hc.navyDeep,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Hc.paper, spreadRadius: 4),
                            BoxShadow(color: Color(0x990F2539), offset: Offset(0, 6), blurRadius: 14, spreadRadius: -4),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(color: Hc.sun, borderRadius: BorderRadius.circular(5)),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 16,
              child: Stack(clipBehavior: Clip.none, children: [
                for (final (m, label, gold) in [
                  (9 * 60, '09', false),
                  (12 * 60, '12', false),
                  (15 * 60, '13:30–16:30', true),
                  (18 * 60, '18', false),
                  (21 * 60, '21', false),
                  (hi, '23:30', false),
                ])
                  Positioned(
                    left: m == lo ? 0 : null,
                    right: m == hi ? 0 : null,
                    child: m == lo || m == hi
                        ? _Label(label, gold)
                        : FractionalTranslation(
                            translation: const Offset(-.5, 0),
                            child: Padding(padding: EdgeInsets.only(left: x(m) * 2), child: _Label(label, gold)),
                          ),
                  ),
              ]),
            ),
          ]),
        ),
      );
    });
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text, this.gold);
  final String text;
  final bool gold;
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: Ht.mono(10.5, spacing: 0, weight: gold ? 600 : 450, color: gold ? const Color(0xFF7A520C) : Hc.muted),
      );
}
