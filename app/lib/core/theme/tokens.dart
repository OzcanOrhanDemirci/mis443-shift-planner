import 'package:flutter/painting.dart';

/// Colour tokens of the "Hasır" concept (design/site/web.html :root).
abstract final class Hc {
  static const ink = Color(0xFF14212F);
  static const ink2 = Color(0xFF3A4250);
  static const muted = Color(0xFF6B6253);
  static const line = Color(0xFFE7DCCB);
  static const line2 = Color(0xFFF1E9DC);
  static const paper = Color(0xFFFFFDF9);
  static const plaster = Color(0xFFF4ECDF);
  static const sand = Color(0xFFEADBC2);
  static const cream = Color(0xFFFBF6EE);
  static const navy = Color(0xFF173E63);
  static const navyDeep = Color(0xFF0F2539);
  static const sea = Color(0xFF2A7FA8);
  static const sun = Color(0xFFE3A72B);
  static const sunLight = Color(0xFFF0BC4E);
  static const sunPale = Color(0xFFF3C877);
  static const sunTint = Color(0xFFF9E7B4);
  static const sunInk = Color(0xFF4A3305);
  static const eveTint = Color(0xFFDFE8F3);
  static const eveInk = Color(0xFF16395C);
  static const eveDot = Color(0xFF24557F);
  static const terra = Color(0xFFB4521C);
  static const terraTint = Color(0xFFF6DCCB);
  static const terraInk = Color(0xFF8A3A10);
  static const ok = Color(0xFF2F5E3A);
  static const okTint = Color(0xFFDDEBD9);
  static const live = Color(0xFF3E9B6A);
  static const offInk = Color(0xFF8B7F6C);
  static const chipBg = Color(0xFFEFE5D4);
  static const segBg = Color(0xFFF4EDE1);
  static const ownerA = Color(0xFFC8692F);
  static const ownerB = Color(0xFF9D4416);
  static const gold = Color(0xFF8A5A0E);

  /// Solid fill for every surface that carries text or controls. The page's
  /// paper grain stays behind; nothing with text is translucent over it.
  static const surface = paper;

  /// Solid fill of the masthead sheet and of labels that stand on the page
  /// ground: a shade under [paper], so white cards and pills still read on it.
  static const sheet = cream;

  /// Quieter solid fill for secondary panels (notes).
  static const surfaceSoft = Color(0xFFF8F2E8);
}

/// Font families bundled in assets/fonts (SIL OFL 1.1).
abstract final class Hf {
  static const serif = 'Fraunces';
  static const sans = 'Bricolage';
  static const mono = 'JetBrainsMono';
}

/// Text style helpers. The fonts are variable: weight and optical size go
/// through [FontVariation] so every platform renders the axis, not a
/// synthesised bold.
abstract final class Ht {
  static TextStyle serif(double size,
      {double weight = 420,
      bool italic = false,
      Color color = Hc.ink,
      double? height,
      double? spacing,
      double? opsz}) {
    return TextStyle(
      fontFamily: Hf.serif,
      fontSize: size,
      color: color,
      height: height,
      letterSpacing: spacing,
      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
      fontWeight: _w(weight),
      fontVariations: [
        FontVariation('wght', weight),
        // Optical size follows the size (display cuts above 72 px), so small
        // figures keep their hairlines.
        FontVariation('opsz', (opsz ?? (size >= 72 ? 144 : size)).clamp(9, 144).toDouble()),
      ],
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  static TextStyle sans(double size,
      {double weight = 450, Color color = Hc.ink, double? height, double? spacing}) {
    return TextStyle(
      fontFamily: Hf.sans,
      fontSize: size,
      color: color,
      height: height,
      letterSpacing: spacing,
      fontWeight: _w(weight),
      fontVariations: [
        FontVariation('wght', weight),
        FontVariation('opsz', size.clamp(12, 96).toDouble()),
      ],
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Uppercase mono label (kickers, day names, captions).
  static TextStyle mono(double size,
      {double weight = 450, Color color = Hc.muted, double spacing = .14, double? height}) {
    return TextStyle(
      fontFamily: Hf.mono,
      fontSize: size,
      color: color,
      height: height,
      letterSpacing: size * spacing,
      fontWeight: _w(weight),
      fontVariations: [FontVariation('wght', weight)],
    );
  }

  static FontWeight _w(double v) {
    final i = ((v / 100).round().clamp(1, 9)) - 1;
    return FontWeight.values[i];
  }
}

/// Shared shadows and radii.
abstract final class Hs {
  static const card = [
    BoxShadow(color: Color(0x14503C1E), spreadRadius: 1, blurRadius: 0),
    BoxShadow(color: Color(0x73462D0F), offset: Offset(0, 30), blurRadius: 60, spreadRadius: -40),
  ];
  static const sheet = [
    BoxShadow(color: Color(0x1A503C1E), spreadRadius: 1, blurRadius: 0),
    BoxShadow(color: Color(0x4D462D0F), offset: Offset(0, 22), blurRadius: 44, spreadRadius: -30),
  ];
  static const float = [
    BoxShadow(color: Color(0x591E1405), offset: Offset(0, 10), blurRadius: 24, spreadRadius: -12),
  ];
  static const navyLift = [
    BoxShadow(color: Color(0xB30F2539), offset: Offset(0, 14), blurRadius: 30, spreadRadius: -14),
  ];
}
