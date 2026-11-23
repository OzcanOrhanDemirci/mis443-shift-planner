import 'dart:convert';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

/// Projected label anchors of a diorama render (design/site/img/*.json):
/// floor name -> pixel position in the PNG.
final _anchorCache = <String, Future<Map<String, Offset>>>{};

Future<Map<String, Offset>> loadAnchors(String asset) => _anchorCache.putIfAbsent(asset, () async {
      final j = jsonDecode(await rootBundle.loadString(asset)) as Map<String, dynamic>;
      return {
        for (final e in j.entries)
          e.key: Offset(((e.value as List)[0] as num).toDouble(), ((e.value as List)[1] as num).toDouble()),
      };
    });

class FloorTag {
  const FloorTag(this.anchor, this.label, this.count, this.offset, {this.selected = false, this.alert = false, this.onTap});
  final String anchor;
  final String label;
  final int count;
  final Offset offset;
  final bool selected;
  final bool alert;
  final VoidCallback? onTap;
}

/// The club model with floor call-outs. [imageRect] places the render
/// inside the stage (it may overflow); tags hang off the projected anchors.
class DioramaScene extends StatelessWidget {
  const DioramaScene({
    super.key,
    required this.image,
    required this.anchors,
    required this.naturalWidth,
    required this.imageLeft,
    required this.imageWidth,
    this.imageTop,
    this.imageBottom,
    required this.tags,
    this.compact = false,
  });

  final String image;
  final String anchors;
  final double naturalWidth;
  final double imageLeft;
  final double imageWidth;
  final double? imageTop;
  final double? imageBottom;
  final List<FloorTag> tags;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final k = imageWidth / naturalWidth;
      final aspect = image.contains('web') ? 1504 / 1600 : 1100 / 1170;
      final imgH = imageWidth * aspect;
      final top = imageTop ?? (box.maxHeight - (imageBottom ?? 0) - imgH);
      return FutureBuilder<Map<String, Offset>>(
        future: loadAnchors(anchors),
        builder: (context, snap) {
          final a = snap.data ?? const {};
          final pts = <(Offset, Offset, FloorTag)>[];
          for (final t in tags) {
            final p = a[t.anchor];
            if (p == null) continue;
            final at = Offset(imageLeft + p.dx * k, top + p.dy * k);
            pts.add((at, at + t.offset, t));
          }
          return Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: imageLeft,
              top: top,
              width: imageWidth,
              child: _Shadowed(child: Image.asset(image, width: imageWidth, filterQuality: FilterQuality.medium)),
            ),
            Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: _LeaderPainter(pts.map((e) => (e.$1, e.$2)).toList(), compact))),
            ),
            for (final (_, end, t) in pts)
              Positioned(
                left: end.dx,
                top: end.dy - (compact ? 17 : 23),
                child: _Tag(tag: t, compact: compact),
              ),
          ]);
        },
      );
    });
  }
}

/// CSS drop-shadow: the model's own silhouette, blurred and lowered.
class _Shadowed extends StatelessWidget {
  const _Shadowed({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Stack(clipBehavior: Clip.none, children: [
          Transform.translate(
            offset: const Offset(0, 30),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: ColorFiltered(
                colorFilter: const ColorFilter.mode(Color(0x61321C06), BlendMode.srcIn),
                child: child,
              ),
            ),
          ),
          child,
        ]),
      );
}

class _LeaderPainter extends CustomPainter {
  _LeaderPainter(this.lines, this.compact);
  final List<(Offset, Offset)> lines;
  final bool compact;
  @override
  void paint(Canvas canvas, Size size) {
    final white = Paint()
      ..color = const Color(0xFFFFF8EC)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final ink = Paint()
      ..color = Hc.ink
      ..strokeWidth = compact ? 1.2 : 1.4;
    for (final (a, b) in lines) {
      canvas.drawLine(a, b, white);
      canvas.drawLine(a, b, ink);
    }
    for (final (a, _) in lines) {
      final r = compact ? 4.0 : 5.0;
      canvas.drawCircle(a, r, Paint()..color = const Color(0xFFFFF8EC));
      canvas.drawCircle(
          a,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = compact ? 1.8 : 2
            ..color = Hc.ink);
    }
  }

  @override
  bool shouldRepaint(_LeaderPainter old) => true;
}

class _Tag extends StatelessWidget {
  const _Tag({required this.tag, required this.compact});
  final FloorTag tag;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final numSize = compact ? 24.0 : 30.0;
    final sel = tag.selected;
    final body = AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.fromLTRB(compact ? 5 : 8, compact ? 5 : 8, compact ? 11 : 14, compact ? 5 : 8),
      decoration: BoxDecoration(
        color: sel ? Hc.navyDeep : const Color(0xF0FFFDF9),
        borderRadius: BorderRadius.circular(999),
        boxShadow: Hs.float,
        border: Border.all(color: const Color(0x0F14212F)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          constraints: BoxConstraints(minWidth: numSize),
          height: numSize,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tag.alert ? Hc.terra : (sel ? Hc.sun : Hc.ink),
            borderRadius: BorderRadius.circular(numSize),
          ),
          child: Text('${tag.count}',
              style: Ht.sans(compact ? 12 : 14, weight: 700, color: sel && !tag.alert ? Hc.navyDeep : Hc.cream)),
        ),
        SizedBox(width: compact ? 7 : 10),
        Text(tag.label, style: Ht.sans(compact ? 12.5 : 13.5, weight: 650, color: sel ? Hc.cream : Hc.ink)),
      ]),
    );
    if (tag.onTap == null) return body;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: tag.onTap, child: body),
    );
  }
}

/// Wicker arch behind the model (web.html .arch-bg).
class WickerArch extends StatelessWidget {
  const WickerArch({super.key, this.topRadius = 330, this.bottomRadius = 34, this.tile = 300});
  final double topRadius;
  final double bottomRadius;
  final double tile;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.vertical(top: Radius.circular(topRadius), bottom: Radius.circular(bottomRadius));
    return Container(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: const [BoxShadow(color: Color(0x8C46280A), offset: Offset(0, 40), blurRadius: 80, spreadRadius: -40)],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/tex/wicker.jpg',
              repeat: ImageRepeat.repeat, scale: 768 / tile, alignment: Alignment.center, fit: BoxFit.none),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x1A3C2008), Color(0x6B3C2008)]),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(-.4, -.64),
                radius: .9,
                colors: [Color(0x8CFFE2AA), Color(0x00FFE2AA)],
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment(0, -.6),
                colors: [Color(0x55281400), Color(0x00281400)],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              border: Border.all(color: const Color(0x8CFFFAF0), width: 10),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.vertical(
                    top: Radius.circular(topRadius - 10), bottom: Radius.circular(bottomRadius - 8)),
                border: Border.all(color: const Color(0x40FFFFFF)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Wicker disc behind the model on the phone (m.html .disc).
class WickerDisc extends StatelessWidget {
  const WickerDisc({super.key, this.size = 330});
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: ClipOval(
          child: Stack(fit: StackFit.expand, children: [
            Image.asset('assets/tex/wicker.jpg', repeat: ImageRepeat.repeat, scale: 768 / 190, fit: BoxFit.none),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x143C2008), Color(0x663C2008)]),
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                    center: Alignment(-.3, -.5), radius: .7, colors: [Color(0x99FFE2AA), Color(0x00FFE2AA)]),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0x8CFFFAF0), width: 7),
              ),
            ),
          ]),
        ),
      );
}
