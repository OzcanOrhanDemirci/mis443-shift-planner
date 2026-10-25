import 'package:flutter/material.dart';

/// Vardiya design system.
///
/// Dark-first "operations console" for a beach club: deep navy surfaces,
/// a sea-teal -> sky gradient as the brand accent and a sunset-amber
/// secondary for overtime/warnings. Light theme mirrors every token so
/// both modes stay corporate and legible (WCAG-minded contrast).
abstract final class V {
  // --- brand ------------------------------------------------------------
  static const teal = Color(0xFF2DD4BF);
  static const sky = Color(0xFF38BDF8);
  static const deep = Color(0xFF0B1220);
  static const amber = Color(0xFFF6A609);
  static const rose = Color(0xFFFB7185);
  static const violet = Color(0xFFA78BFA);
  static const green = Color(0xFF34D399);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [teal, sky],
  );
  static const sunsetGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [amber, rose],
  );

  // --- semantic shifts ----------------------------------------------------
  static const shiftMorning = Color(0xFF59D2BE); // amber-tinged teal for S
  static const shiftEvening = Color(0xFF7FB5F5); // dusk blue for A
  static const shiftNight = Color(0xFFB49CFA); // violet for G
  static const shiftOff = Color(0xFF8A94A8); // slate for İzin
  static const shiftLeave = Color(0xFFF2A0C0); // rose for Rapor

  static Color shiftColor(String shift) => switch (shift) {
        'MORNING' => shiftMorning,
        'EVENING' => shiftEvening,
        'NIGHT' => shiftNight,
        'OFF' => shiftOff,
        'LEAVE' => shiftLeave,
        _ => shiftOff,
      };

  static String shiftLabel(String shift) => switch (shift) {
        'MORNING' => 'S',
        'EVENING' => 'A',
        'NIGHT' => 'G',
        'OFF' => 'İ',
        'LEAVE' => 'R',
        _ => '?',
      };

  static String shiftLong(String shift) => switch (shift) {
        'MORNING' => 'Sabah',
        'EVENING' => 'Akşam',
        'NIGHT' => 'Gece',
        'OFF' => 'İzin',
        'LEAVE' => 'Rapor',
        _ => '-',
      };

  // --- light tokens -------------------------------------------------------
  static const lightBg = Color(0xFFF4F7FB);
  static const lightSurface = Colors.white;

  static ThemeData dark() => _base(Brightness.dark).copyWith(
        scaffoldBackgroundColor: deep,
        cardColor: const Color(0xFF131C2E),
        textTheme: _text(Brightness.dark),
      );

  static ThemeData light() => _base(Brightness.light).copyWith(
        scaffoldBackgroundColor: lightBg,
        cardColor: lightSurface,
        textTheme: _text(Brightness.light),
      );

  static ThemeData _base(Brightness b) {
    final scheme = ColorScheme.fromSeed(
      seedColor: teal,
      brightness: b,
      primary: teal,
      secondary: amber,
      tertiary: violet,
      error: rose,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: 'Segoe UI',
      splashFactory: InkSparkle.splashFactory,
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: b == Brightness.dark ? const Color(0xE60D1524) : Colors.white,
        indicatorColor: teal.withValues(alpha: .18),
        elevation: 0,
        height: 68,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: b == Brightness.dark ? const Color(0xFF0E1626) : Colors.white,
        indicatorColor: teal.withValues(alpha: .16),
        selectedIconTheme: const IconThemeData(color: teal),
        selectedLabelTextStyle: const TextStyle(
            color: teal, fontWeight: FontWeight.w700, fontSize: 12.5),
        unselectedLabelTextStyle: TextStyle(
            color: b == Brightness.dark ? Colors.white60 : Colors.black54,
            fontSize: 12),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: b == Brightness.dark ? Colors.white.withValues(alpha: .05) : Colors.black.withValues(alpha: .03),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: teal, width: 1.6),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: teal,
          foregroundColor: const Color(0xFF06251F),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          side: BorderSide(color: teal.withValues(alpha: .55)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: b == Brightness.dark ? const Color(0xFF1B2740) : const Color(0xFF14213A),
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: DividerThemeData(
        color: b == Brightness.dark ? Colors.white.withValues(alpha: .07) : Colors.black.withValues(alpha: .06),
        thickness: 1,
      ),
    );
  }

  static TextTheme _text(Brightness b) {
    final base = b == Brightness.dark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    return base
        .apply(
          bodyColor: b == Brightness.dark ? const Color(0xFFE6ECF7) : const Color(0xFF16233A),
          displayColor: b == Brightness.dark ? Colors.white : const Color(0xFF0B1626),
        )
        .copyWith(
          headlineSmall: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.5),
          titleLarge: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: -.3),
          titleMedium: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: -.2),
          titleSmall: const TextStyle(fontWeight: FontWeight.w700),
          labelSmall: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 10.5,
            letterSpacing: 1.2,
            color: b == Brightness.dark ? Colors.white54 : Colors.black45,
          ),
        );
  }
}

/// Glassy gradient-bordered card — the signature surface of the app.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Gradient? gradient;
  final Color? glow;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.gradient,
    this.glow,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: gradient ??
            (dark
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.white.withValues(alpha: .055),
                      Colors.white.withValues(alpha: .02),
                    ],
                  )
                : const LinearGradient(colors: [Colors.white, Color(0xFFFBFDFF)])),
        border: Border.all(
          color: dark ? Colors.white.withValues(alpha: .09) : const Color(0xFFE3EAF4),
        ),
        boxShadow: [
          BoxShadow(
            color: dark
                ? Colors.black.withValues(alpha: .35)
                : const Color(0x14233A6B).withValues(alpha: .12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
          if (glow != null)
            BoxShadow(color: glow!.withValues(alpha: .25), blurRadius: 26, offset: const Offset(0, 2)),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(18), child: Padding(padding: padding, child: child)),
    );
  }
}

/// Circular avatar with the person's initials on a deterministic tint.
class InitialAvatar extends StatelessWidget {
  final String name;
  final double size;

  const InitialAvatar(this.name, {super.key, this.size = 34});

  @override
  Widget build(BuildContext context) {
    final tint = avatarColor(name);
    final initials = name.trim().isEmpty
        ? '?'
        : name.trim().split(RegExp(r'\s+')).map((w) => w[0]).take(2).join().toUpperCase();
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: [tint, tint.withValues(alpha: .55)]),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: const Color(0xFF0A1220),
          fontWeight: FontWeight.w800,
          fontSize: size * .36,
        ),
      ),
    );
  }

  static Color avatarColor(String name) {
    const palette = [V.teal, V.sky, V.amber, V.rose, V.violet, V.green, Color(0xFF7DD3FC)];
    var h = 0;
    for (final c in name.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return palette[h % palette.length];
  }
}

/// Small pill for statuses/counts.
class StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusPill(this.label, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: .45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: .2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Overline label used across section headers.
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: Theme.of(context).textTheme.labelSmall);
}

/// Brand logotype: gradient wave mark + wordmark.
class VardiyaMark extends StatelessWidget {
  final double size;
  const VardiyaMark({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: V.brandGradient,
            borderRadius: BorderRadius.circular(size * .3),
            boxShadow: [BoxShadow(color: V.teal.withValues(alpha: .35), blurRadius: 16)],
          ),
          child: CustomPaint(painter: _WavePainter()),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'VARDİYA',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: size * .38,
                letterSpacing: 3,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            Text(
              'Kıyı Kulübü · Operasyon',
              style: TextStyle(
                fontSize: size * .2,
                letterSpacing: 1.4,
                color: V.teal,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _WavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF06251F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .09
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 2; i++) {
      final path = Path();
      final y = size.height * (.42 + i * .24);
      path.moveTo(size.width * .18, y);
      path.cubicTo(
        size.width * .38, y - size.height * .16,
        size.width * .62, y + size.height * .16,
        size.width * .84, y - size.height * .02,
      );
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Tiny sparkline for KPI cards (no chart dependency).
class Sparkline extends StatelessWidget {
  final List<double> values;
  final Color color;
  final double height;

  const Sparkline({super.key, required this.values, required this.color, this.height = 34});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SparkPainter(values: values, color: color)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  _SparkPainter({required this.values, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final min = values.reduce((a, b) => a < b ? a : b);
    final max = values.reduce((a, b) => a > b ? a : b);
    final span = (max - min) == 0 ? 1.0 : max - min;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: .30), color.withValues(alpha: 0)],
      ).createShader(Offset.zero & size);
    final path = Path();
    final area = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 4 - (size.height - 8) * (values[i] - min) / span;
      if (i == 0) {
        path.moveTo(x, y);
        area.moveTo(x, size.height);
      } else {
        path.lineTo(x, y);
        area.lineTo(x, y);
      }
    }
    area.lineTo(size.width, size.height);
    area.close();
    canvas.drawPath(area, fill);
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) => old.values != values;
}

/// Animated counter that rolls to new values.
class AnimatedNumber extends StatelessWidget {
  final double value;
  final String suffix;
  final TextStyle? style;
  final int decimals;

  const AnimatedNumber(this.value,
      {super.key, this.suffix = '', this.style, this.decimals = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        v.toStringAsFixed(decimals) + suffix,
        style: style,
      ),
    );
  }
}
