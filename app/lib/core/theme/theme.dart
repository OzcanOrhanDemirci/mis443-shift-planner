import 'package:flutter/material.dart';

import 'tokens.dart';

/// Material theme dressed in the concept's tokens. Most surfaces are custom
/// widgets; this covers the stock ones (fields, dialogs, menus, snackbars).
ThemeData hasirTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Hc.navy,
    brightness: Brightness.light,
    surface: Hc.paper,
    primary: Hc.navyDeep,
    secondary: Hc.sun,
    error: Hc.terra,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Hc.plaster,
    fontFamily: Hf.sans,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
  );
  OutlineInputBorder border(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: w));
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Hc.ink, displayColor: Hc.ink, fontFamily: Hf.sans),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: const Color(0xFFFBF7F0),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      labelStyle: Ht.sans(14.5, color: Hc.muted),
      floatingLabelStyle: Ht.sans(13, weight: 600, color: Hc.navy),
      hintStyle: Ht.sans(14.5, color: Hc.muted),
      border: border(Hc.line),
      enabledBorder: border(Hc.line),
      focusedBorder: border(Hc.navy, 1.6),
      errorBorder: border(Hc.terra),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Hc.navy, selectionColor: Color(0x55E3A72B)),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: Hc.navyDeep, borderRadius: BorderRadius.circular(10)),
      textStyle: Ht.sans(12.5, weight: 500, color: Hc.cream, height: 1.4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    dialogTheme: DialogThemeData(backgroundColor: Hc.paper, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28))),
    popupMenuTheme: PopupMenuThemeData(
      color: Hc.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Hc.navyDeep,
      contentTextStyle: Ht.sans(14, weight: 550, color: Hc.cream),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      // On a phone a message stands clear of the floating tab bar instead
      // of lying across it (a message given a width, on desktop, is centred).
      insetPadding: const EdgeInsets.fromLTRB(14, 5, 14, 96),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(Hc.ink.withValues(alpha: .25)),
      radius: const Radius.circular(8),
      thickness: const WidgetStatePropertyAll(6),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Hc.navy),
  );
}
