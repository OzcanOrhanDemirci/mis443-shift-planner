import 'package:flutter/widgets.dart';

/// The concept's line icons (24-unit viewBox, round caps), drawn as paths so
/// they match design/site exactly instead of a generic icon font.
enum HIcon {
  sun,
  moon,
  bell,
  calendar,
  layers,
  chat,
  people,
  arrowRight,
  refresh,
  check,
  alert,
  chart,
  clock,
  plus,
  close,
  swap,
  logout,
  send,
  paste,
  edit,
  chevronLeft,
  chevronRight,
  user,
  night,
}

class HIconView extends StatelessWidget {
  const HIconView(this.icon, {super.key, this.size = 20, this.color, this.stroke = 1.8});
  final HIcon icon;
  final double size;
  final Color? color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFF14212F);
    return CustomPaint(size: Size.square(size), painter: _IconPainter(icon, c, stroke));
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.color, this.stroke);
  final HIcon icon;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;
    Path path() => Path();
    switch (icon) {
      case HIcon.sun:
        canvas.drawCircle(const Offset(12, 12), 4, p);
        for (final (a, b) in const [
          (Offset(12, 2.5), Offset(12, 4.5)),
          (Offset(12, 19.5), Offset(12, 21.5)),
          (Offset(2.5, 12), Offset(4.5, 12)),
          (Offset(19.5, 12), Offset(21.5, 12)),
          (Offset(5.3, 5.3), Offset(6.7, 6.7)),
          (Offset(17.3, 17.3), Offset(18.7, 18.7)),
          (Offset(5.3, 18.7), Offset(6.7, 17.3)),
          (Offset(17.3, 6.7), Offset(18.7, 5.3)),
        ]) {
          canvas.drawLine(a, b, p);
        }
      case HIcon.moon:
        canvas.drawPath(
            path()
              ..moveTo(20, 14.5)
              ..arcToPoint(const Offset(9.5, 4), radius: const Radius.circular(8))
              ..arcToPoint(const Offset(20, 14.5), radius: const Radius.circular(8), largeArc: true, clockwise: false)
              ..close(),
            p);
      case HIcon.night:
        canvas.drawPath(
            path()
              ..moveTo(20, 14.5)
              ..arcToPoint(const Offset(9.5, 4), radius: const Radius.circular(8))
              ..arcToPoint(const Offset(20, 14.5), radius: const Radius.circular(8), largeArc: true, clockwise: false)
              ..close(),
            fill);
      case HIcon.bell:
        canvas.drawPath(
            path()
              ..moveTo(6, 16)
              ..lineTo(6, 11)
              ..arcToPoint(const Offset(18, 11), radius: const Radius.circular(6))
              ..lineTo(18, 16)
              ..lineTo(19.5, 18)
              ..lineTo(4.5, 18)
              ..close(),
            p);
        canvas.drawPath(
            path()
              ..moveTo(10, 20.5)
              ..arcToPoint(const Offset(14, 20.5), radius: const Radius.circular(2), clockwise: false),
            p);
      case HIcon.calendar:
        canvas.drawRRect(RRect.fromLTRBR(3, 5, 21, 21, const Radius.circular(3)), p);
        canvas.drawLine(const Offset(3, 10), const Offset(21, 10), p);
        canvas.drawLine(const Offset(8, 3), const Offset(8, 7), p);
        canvas.drawLine(const Offset(16, 3), const Offset(16, 7), p);
      case HIcon.layers:
        canvas.drawPath(
            path()
              ..moveTo(12, 3)
              ..lineTo(21, 8)
              ..lineTo(12, 13)
              ..lineTo(3, 8)
              ..close(),
            p);
        canvas.drawPath(
            path()
              ..moveTo(3, 13)
              ..lineTo(12, 18)
              ..lineTo(21, 13),
            p);
      case HIcon.chat:
        canvas.drawPath(
            path()
              ..moveTo(4, 5)
              ..lineTo(20, 5)
              ..lineTo(20, 16)
              ..lineTo(9, 16)
              ..lineTo(4, 20)
              ..close(),
            p);
      case HIcon.people:
        canvas.drawCircle(const Offset(9, 8), 3.5, p);
        canvas.drawPath(
            path()
              ..moveTo(2.5, 20)
              ..cubicTo(3.3, 16.4, 5.9, 14.5, 9, 14.5)
              ..cubicTo(12.1, 14.5, 14.7, 16.4, 15.5, 20),
            p);
        canvas.drawPath(
            path()
              ..moveTo(16, 4.6)
              ..arcToPoint(const Offset(16, 11.4), radius: const Radius.circular(3.5)),
            p);
        canvas.drawPath(
            path()
              ..moveTo(18, 14.8)
              ..cubicTo(19.9, 15.5, 21.1, 17.2, 21.5, 20),
            p);
      case HIcon.user:
        canvas.drawCircle(const Offset(12, 8), 4, p);
        canvas.drawPath(
            path()
              ..moveTo(4.5, 20.5)
              ..cubicTo(5.5, 16.5, 8.5, 14.5, 12, 14.5)
              ..cubicTo(15.5, 14.5, 18.5, 16.5, 19.5, 20.5),
            p);
      case HIcon.arrowRight:
        canvas.drawLine(const Offset(5, 12), const Offset(19, 12), p);
        canvas.drawPath(
            path()
              ..moveTo(13, 6)
              ..lineTo(19, 12)
              ..lineTo(13, 18),
            p);
      case HIcon.chevronRight:
        canvas.drawPath(
            path()
              ..moveTo(9, 5.5)
              ..lineTo(15.5, 12)
              ..lineTo(9, 18.5),
            p);
      case HIcon.chevronLeft:
        canvas.drawPath(
            path()
              ..moveTo(15, 5.5)
              ..lineTo(8.5, 12)
              ..lineTo(15, 18.5),
            p);
      case HIcon.refresh:
        canvas.drawPath(
            path()
              ..moveTo(20, 11)
              ..arcToPoint(const Offset(17.7, 16.7), radius: const Radius.circular(8), largeArc: true, clockwise: false),
            p);
        canvas.drawPath(
            path()
              ..moveTo(20, 5)
              ..lineTo(20, 11)
              ..lineTo(14, 11),
            p);
      case HIcon.check:
        canvas.drawPath(
            path()
              ..moveTo(5, 12.5)
              ..lineTo(9.5, 17)
              ..lineTo(19, 7.5),
            p);
      case HIcon.alert:
        canvas.drawCircle(const Offset(12, 12), 9, p);
        canvas.drawLine(const Offset(12, 7.5), const Offset(12, 13), p);
        canvas.drawLine(const Offset(12, 16.5), const Offset(12, 16.51), p);
      case HIcon.chart:
        canvas.drawLine(const Offset(4, 20), const Offset(20, 20), p);
        canvas.drawLine(const Offset(7, 16), const Offset(7, 11), p);
        canvas.drawLine(const Offset(12, 16), const Offset(12, 6), p);
        canvas.drawLine(const Offset(17, 16), const Offset(17, 9), p);
      case HIcon.clock:
        canvas.drawCircle(const Offset(12, 12), 9, p);
        canvas.drawPath(
            path()
              ..moveTo(12, 7)
              ..lineTo(12, 12)
              ..lineTo(15.5, 14),
            p);
      case HIcon.plus:
        canvas.drawLine(const Offset(12, 5), const Offset(12, 19), p);
        canvas.drawLine(const Offset(5, 12), const Offset(19, 12), p);
      case HIcon.close:
        canvas.drawLine(const Offset(6, 6), const Offset(18, 18), p);
        canvas.drawLine(const Offset(18, 6), const Offset(6, 18), p);
      case HIcon.swap:
        canvas.drawPath(
            path()
              ..moveTo(4, 8)
              ..lineTo(19, 8)
              ..moveTo(15, 4)
              ..lineTo(19, 8)
              ..lineTo(15, 12),
            p);
        canvas.drawPath(
            path()
              ..moveTo(20, 16)
              ..lineTo(5, 16)
              ..moveTo(9, 12)
              ..lineTo(5, 16)
              ..lineTo(9, 20),
            p);
      case HIcon.logout:
        canvas.drawPath(
            path()
              ..moveTo(10, 4)
              ..lineTo(5, 4)
              ..lineTo(5, 20)
              ..lineTo(10, 20),
            p);
        canvas.drawLine(const Offset(10, 12), const Offset(20, 12), p);
        canvas.drawPath(
            path()
              ..moveTo(16, 8)
              ..lineTo(20, 12)
              ..lineTo(16, 16),
            p);
      case HIcon.send:
        canvas.drawPath(
            path()
              ..moveTo(4, 12)
              ..lineTo(20, 4)
              ..lineTo(14, 20)
              ..lineTo(11, 13)
              ..close(),
            p);
      case HIcon.paste:
        canvas.drawRRect(RRect.fromLTRBR(5, 5, 19, 21, const Radius.circular(2.5)), p);
        canvas.drawRRect(RRect.fromLTRBR(9, 3, 15, 7, const Radius.circular(1.5)), p);
        canvas.drawLine(const Offset(9, 12), const Offset(15, 12), p);
        canvas.drawLine(const Offset(9, 16), const Offset(13, 16), p);
      case HIcon.edit:
        canvas.drawPath(
            path()
              ..moveTo(4, 20)
              ..lineTo(4.8, 16)
              ..lineTo(15.5, 5.3)
              ..lineTo(18.7, 8.5)
              ..lineTo(8, 19.2)
              ..close(),
            p);
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.color != color || old.stroke != stroke;
}
