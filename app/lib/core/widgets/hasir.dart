import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../util/format.dart';
import 'hicons.dart';

/// Plaster page background with a warm wash and paper grain (web.html .page).
class PlasterBackground extends StatelessWidget {
  const PlasterBackground({super.key, required this.child, this.tile = 820});
  final Widget child;
  final double tile;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Hc.plaster,
              image: DecorationImage(
                image: const AssetImage('assets/tex/plaster.jpg'),
                repeat: ImageRepeat.repeat,
                scale: 1024 / tile,
                alignment: Alignment.topLeft,
              ),
            ),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xCCF4ECDF), Color(0xE6F4ECDF), Color(0xF0EFE5D4)],
                  stops: [0, .4, 1],
                ),
              ),
            ),
          ),
        ),
        // The paper grain is decoration of the page only: it sits under the
        // content, and every surface that carries text is a solid fill.
        const IgnorePointer(child: Grain()),
        child,
      ],
    );
  }
}

class Grain extends StatelessWidget {
  const Grain({super.key, this.opacity = .55});
  final double opacity;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Opacity(
          opacity: opacity,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/tex/grain.png'),
                repeat: ImageRepeat.repeat,
                scale: 1.4,
                alignment: Alignment.topLeft,
              ),
            ),
          ),
        ),
      );
}

/// The clean sheet at the top of every page: it carries the header, the big
/// title, its intro line and whatever else the hero says, so no text sits on
/// the page's paper grain. On a phone it runs edge to edge from the top of
/// the screen and ends in a rounded hem; on the desktop ([inset]) it is a
/// rounded sheet as wide as the content column.
class Masthead extends StatelessWidget {
  const Masthead({super.key, required this.child, this.inset = false, this.clip = false});
  final Widget child;
  final bool inset;

  /// Cut what hangs over the edge (the phone's wicker disc).
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final radius = inset
        ? BorderRadius.circular(44)
        : const BorderRadius.vertical(bottom: Radius.circular(34));
    return DecoratedBox(
      decoration: BoxDecoration(color: Hc.sheet, borderRadius: radius, boxShadow: Hs.sheet),
      child: clip ? ClipRRect(borderRadius: radius, child: child) : child,
    );
  }
}

/// A small label that stands on the page ground between cards (list
/// titles, footer lines): mono text on its own clean pill.
class GroundLabel extends StatelessWidget {
  const GroundLabel(this.text, {super.key, this.note, this.accent = false});
  final String text;
  final String? note;
  final bool accent;
  @override
  Widget build(BuildContext context) => Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Hc.sheet,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x1A503C1E)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Ht.mono(10.5, weight: 600, spacing: .14, color: accent ? Hc.terra : Hc.ink2)),
          ),
          if (note != null) ...[
            const SizedBox(width: 8),
            Text(note!, style: Ht.sans(12.5, weight: 600, color: Hc.muted)),
          ],
        ]),
      );
}

/// White paper card (web.html .card).
class PaperCard extends StatelessWidget {
  const PaperCard({super.key, required this.child, this.padding, this.radius = 30, this.clip = false});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Hc.paper,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: Hs.card,
      ),
      child: clip ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: body) : body,
    );
  }
}

/// Translucent outlined panel (web.html .note).
class NotePanel extends StatelessWidget {
  const NotePanel({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(26, 24, 26, 24)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: Hc.surfaceSoft,
          border: Border.all(color: const Color(0x38785F3C)),
        ),
        child: child,
      );
}

/// The parasol logo on a navy tile.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 44});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Hc.navyDeep,
          borderRadius: BorderRadius.circular(size * .32),
          border: Border.all(color: const Color(0x14FFFFFF)),
        ),
        alignment: Alignment.center,
        child: CustomPaint(size: Size.square(size * .64), painter: _ParasolPainter()),
      );
}

class _ParasolPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 28);
    final roof = Path()
      ..moveTo(3, 12.5)
      ..lineTo(14, 5)
      ..lineTo(25, 12.5)
      ..close();
    canvas.drawPath(roof, Paint()..color = Hc.sun);
    final s = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(roof, s..color = Hc.sunPale..strokeWidth = 1.2);
    s.strokeWidth = 1.1;
    for (final (a, b) in const [
      (Offset(5.5, 12.5), Offset(4.9, 15.1)),
      (Offset(9, 12.5), Offset(8.7, 15.5)),
      (Offset(12.5, 12.5), Offset(12.5, 15.1)),
      (Offset(15.5, 12.5), Offset(15.5, 15.5)),
      (Offset(19, 12.5), Offset(19.3, 15.1)),
      (Offset(22.5, 12.5), Offset(23.1, 15.5)),
    ]) {
      canvas.drawLine(a, b, s);
    }
    canvas.drawLine(const Offset(14, 12.5), const Offset(14, 23.5), s..color = Hc.cream..strokeWidth = 1.6);
    canvas.drawLine(const Offset(8, 23.5), const Offset(20, 23.5), s..color = const Color(0xFF5FA8C9));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Mono uppercase kicker with rules: HAFTA 30 —— SEZONUN ZİRVESİ —— 2026.
class Kicker extends StatelessWidget {
  const Kicker(this.parts, {super.key, this.size = 12, this.rule = 44});
  final List<String> parts;
  final double size;
  final double rule;
  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final (i, p) in parts.indexed) {
      if (i > 0) {
        children.add(Container(
            width: rule, height: 1, margin: EdgeInsets.symmetric(horizontal: size), color: Hc.muted.withValues(alpha: .5)));
      }
      children.add(Text(upperOf(context, p),
          style: Ht.mono(size, spacing: .18, weight: i == 0 ? 600 : 450, color: i == 0 ? Hc.terra : Hc.muted)));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: children);
  }
}

/// Navy pill with the sun-dot arrow (web.html .btn.primary).
class PrimaryPill extends StatelessWidget {
  const PrimaryPill({super.key, required this.label, this.onPressed, this.busy = false, this.height = 52, this.icon = HIcon.arrowRight});
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final double height;
  final HIcon icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return _Pressable(
      onTap: enabled ? onPressed : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onPressed == null ? .45 : 1,
        child: Container(
          height: height,
          padding: EdgeInsets.only(left: height * .46, right: height * .2),
          decoration: BoxDecoration(
            color: Hc.navyDeep,
            borderRadius: BorderRadius.circular(height),
            boxShadow: Hs.navyLift,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label, style: Ht.sans(height * .3, weight: 650, color: Hc.cream)),
            SizedBox(width: height * .2),
            Container(
              width: height * .54,
              height: height * .54,
              decoration: const BoxDecoration(color: Hc.sun, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: busy
                  ? SizedBox(
                      width: height * .26,
                      height: height * .26,
                      child: const CircularProgressIndicator(strokeWidth: 2.2, color: Hc.navyDeep))
                  : HIconView(icon, size: height * .27, color: Hc.navyDeep, stroke: 2.6),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Light outlined pill (web.html .btn.ghost).
class GhostPill extends StatelessWidget {
  const GhostPill({super.key, required this.label, this.icon, this.onPressed, this.height = 52, this.busy = false, this.dark = false, this.expand = false});
  final String label;
  final HIcon? icon;
  final VoidCallback? onPressed;
  final double height;
  final bool busy;
  final bool dark;

  /// Fill the available width with the label centred.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? const Color(0xFFF5EFE4) : Hc.ink;
    return _Pressable(
      onTap: busy ? null : onPressed,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 150),
        opacity: onPressed == null ? .45 : 1,
        child: Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: height * .44),
          alignment: expand ? Alignment.center : null,
          decoration: BoxDecoration(
            color: dark ? Colors.transparent : Hc.surface,
            borderRadius: BorderRadius.circular(height),
            border: Border.all(color: dark ? const Color(0x38FFFFFF) : const Color(0x2414212F)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (busy)
              SizedBox(width: height * .3, height: height * .3, child: CircularProgressIndicator(strokeWidth: 2, color: fg))
            else if (icon != null)
              HIconView(icon!, size: height * .33, color: fg, stroke: 2),
            if (icon != null || busy) SizedBox(width: height * .19),
            Text(label, style: Ht.sans(height * .3, weight: 650, color: fg)),
          ]),
        ),
      ),
    );
  }
}

/// Gold pill (web.html .req .acts .y).
class GoldPill extends StatelessWidget {
  const GoldPill({super.key, required this.label, this.onPressed, this.height = 48, this.busy = false, this.expand = false});
  final String label;
  final VoidCallback? onPressed;
  final double height;
  final bool busy;
  final bool expand;
  @override
  Widget build(BuildContext context) => _Pressable(
        onTap: busy ? null : onPressed,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: onPressed == null ? .45 : 1,
          child: Container(
            height: height,
            padding: EdgeInsets.symmetric(horizontal: height * .5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              gradient: const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Hc.sunLight, Hc.sun]),
            ),
            alignment: Alignment.center,
            child: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Hc.navyDeep))
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, softWrap: false, style: Ht.sans(height * .31, weight: 700, color: Hc.navyDeep)),
                  ),
          ),
        ),
      );
}

class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  var _down = false;
  var _hover = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    // With nothing to do on a tap, stay out of the way: a detector here
    // would win the tap from a parent that does handle it (the avatar
    // inside the account menu button).
    if (!enabled) return widget.child;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 120),
          scale: _down ? .97 : (_hover && enabled ? 1.015 : 1),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Simple tappable wrapper with hover cursor and press feedback.
class Tap extends StatelessWidget {
  const Tap({super.key, required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _Pressable(onTap: onTap, child: child);
}

/// Segmented pill control (web.html .seg).
class SegPills<T> extends StatelessWidget {
  const SegPills({super.key, required this.items, required this.value, required this.onChanged, this.dark = false, this.expand = false, this.height = 30});
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;
  final bool dark;
  final bool expand;
  final double height;

  @override
  Widget build(BuildContext context) {
    Widget item((T, String) it) {
      final on = it.$1 == value;
      final child = Tap(
        onTap: () => onChanged(it.$1),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? (dark ? Hc.navyDeep : Hc.paper) : Colors.transparent,
            borderRadius: BorderRadius.circular(height),
            boxShadow: on && !dark
                ? const [BoxShadow(color: Color(0x40281905), offset: Offset(0, 2), blurRadius: 6, spreadRadius: -2)]
                : null,
          ),
          // a label wider than its pill (a long word in another language)
          // shrinks to fit instead of being cut
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(it.$2,
                maxLines: 1,
                style: Ht.sans(height * .44,
                    weight: on ? 650 : 450, color: on ? (dark ? Hc.cream : Hc.ink) : Hc.ink2)),
          ),
        ),
      );
      return expand ? Expanded(child: child) : child;
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          color: dark ? const Color(0xFFF2EADC) : Hc.segBg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: [for (final it in items) item(it)]),
    );
  }
}

/// Initial in a soft circle (web.html .ini).
class Initial extends StatelessWidget {
  const Initial(this.text, {super.key, this.size = 30, this.bg = Hc.chipBg, this.fg = Hc.ink});
  final String text;
  final double size;
  final Color bg;
  final Color fg;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: bg, shape: BoxShape.circle, border: Border.all(color: const Color(0x14503C1E))),
        child: Text(text, style: Ht.sans(size * .42, weight: 700, color: fg)),
      );
}

/// Owner avatar in terracotta (web.html .avatar).
class OwnerAvatar extends StatelessWidget {
  const OwnerAvatar(this.letter, {super.key, this.size = 42, this.onTap});
  final String letter;
  final double size;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Hc.ownerA, Hc.ownerB]),
            boxShadow: const [BoxShadow(color: Color(0xE6FFFDF9), spreadRadius: 3)],
          ),
          child: Text(letter, style: Ht.sans(size * .36, weight: 700, color: Colors.white)),
        ),
      );
}

/// "CANLI · 14:00" pill.
class LivePill extends StatelessWidget {
  const LivePill(this.text, {super.key, this.live = true, this.height = 40});
  final String text;
  final bool live;
  final double height;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Hc.surface,
          borderRadius: BorderRadius.circular(height),
          border: Border.all(color: const Color(0x1214212F)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: live ? Hc.live : Hc.sun,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: (live ? Hc.live : Hc.sun).withValues(alpha: .18), spreadRadius: 4)],
            ),
          ),
          const SizedBox(width: 9),
          Text(text, style: Ht.mono(12, spacing: .06, color: Hc.ink2)),
        ]),
      );
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton(this.icon, {super.key, this.onTap, this.size = 42, this.tooltip, this.badge = 0});
  final HIcon icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  final int badge;
  @override
  Widget build(BuildContext context) {
    Widget w = Tap(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Hc.surface,
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0x1214212F)),
        ),
        child: HIconView(icon, size: size * .45, color: Hc.ink),
      ),
    );
    if (badge > 0) {
      w = Stack(clipBehavior: Clip.none, children: [
        w,
        Positioned(right: -2, top: -2, child: CountDot(badge)),
      ]);
    }
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

class CountDot extends StatelessWidget {
  const CountDot(this.n, {super.key});
  final int n;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 20),
        height: 20,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: Hc.terra, borderRadius: BorderRadius.circular(10)),
        child: Text('$n', style: Ht.sans(11.5, weight: 700, color: Colors.white)),
      );
}

/// Woven strip between hero and content (web.html .weave).
class WeaveBand extends StatelessWidget {
  const WeaveBand({super.key, this.height = 18});
  final double height;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height / 2),
          image: const DecorationImage(
              image: AssetImage('assets/tex/weave.jpg'), fit: BoxFit.none, repeat: ImageRepeat.repeatX, scale: 2.4),
          boxShadow: const [BoxShadow(color: Color(0x993C230A), offset: Offset(0, 10), blurRadius: 20, spreadRadius: -14)],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(height / 2),
          gradient: const LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x1FFFFFFF), Color(0x2E000000)]),
          border: const Border(top: BorderSide(color: Color(0x59FFFFFF))),
        ),
      );
}

/// Section header inside the roster: MUTFAK VE BAR  6 kişi ———
class GroupRule extends StatelessWidget {
  const GroupRule(this.title, this.note, {super.key, this.padding = const EdgeInsets.fromLTRB(28, 16, 28, 8)});
  final String title;
  final String note;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(children: [
          Text(upperOf(context, title), style: Ht.mono(11, weight: 600, spacing: .16, color: Hc.ink2)),
          const SizedBox(width: 12),
          Text(note, style: Ht.sans(12.5, color: Hc.muted)),
          const SizedBox(width: 12),
          const Expanded(child: Divider(height: 1, thickness: 1, color: Hc.line)),
        ]),
      );
}

/// A small coloured dot with a label, for legends.
class DotLabel extends StatelessWidget {
  const DotLabel(this.color, this.label, {super.key, this.textColor = Hc.muted, this.outline = false, this.size = 12});
  final Color color;
  final String label;
  final Color textColor;
  final bool outline;
  final double size;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: outline ? null : color,
            shape: BoxShape.circle,
            border: outline ? Border.all(color: color, width: 1.5) : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Ht.sans(size, color: textColor)),
      ]);
}

/// Hatched fill used for days off and gaps.
class HatchPainter extends CustomPainter {
  HatchPainter(this.color, {this.gap = 6, this.width = 1.5});
  final Color color;
  final double gap;
  final double width;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final n = ((size.width + size.height) / gap).ceil();
    for (var i = -1; i <= n; i++) {
      final x = i * gap;
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(HatchPainter old) => old.color != color;
}

/// Inline error / info line.
class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.error = true});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: error ? Hc.terraTint : Hc.okTint,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(children: [
          HIconView(error ? HIcon.alert : HIcon.check, size: 16, color: error ? Hc.terraInk : Hc.ok, stroke: 2),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Ht.sans(13.5, weight: 550, color: error ? Hc.terraInk : Hc.ok))),
        ]),
      );
}

double clampD(double v, double lo, double hi) => math.max(lo, math.min(hi, v));
