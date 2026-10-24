import 'package:flutter/material.dart';

/// Server endpoints come from --dart-define; no secrets ship in the APK.
class AppConfig {
  static const pbUrl = String.fromEnvironment('PB_URL',
      defaultValue: 'http://127.0.0.1:8090');
  static const engineUrl = String.fromEnvironment('ENGINE_URL',
      defaultValue: 'http://127.0.0.1:8000');
}

/// Consistent role and floor colors (colorblind-friendly Okabe-Ito based).
class AppColors {
  static const floors = {
    'UP': Color(0xFF0072B2),
    'MID': Color(0xFF009E73),
    'LOW': Color(0xFFD55E00),
  };
  static const shifts = {
    'MORNING': Color(0xFFF0E442),
    'EVENING': Color(0xFF0072B2),
    'NIGHT': Color(0xFF7B52AB),
    'OFF': Color(0xFFB7B7B7),
    'LEAVE': Color(0xFFCC79A7),
  };
}

ThemeData buildTheme(Brightness brightness) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF0072B2),
    brightness: brightness,
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    cardTheme: const CardThemeData(margin: EdgeInsets.all(6)),
  );
}
