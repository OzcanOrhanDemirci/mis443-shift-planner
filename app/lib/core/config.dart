/// Build-time configuration. Server addresses come from --dart-define; with
/// no PB_URL the app runs on the in-memory sample club. No secret lives here.
abstract final class AppConfig {
  static const pbUrl = String.fromEnvironment('PB_URL');
  static const engineUrl = String.fromEnvironment('ENGINE_URL');

  /// Optional fixed "now" (ISO 8601) for demos and screenshots, e.g.
  /// 2026-07-24T14:00. The sample club's season is June-September 2026.
  static const demoNow = String.fromEnvironment('DEMO_NOW');

  /// Screenshot helpers: sign in as this e-mail (sample mode only) and open
  /// this route at start.
  static const demoAs = String.fromEnvironment('DEMO_AS');
  static const demoRoute = String.fromEnvironment('DEMO_ROUTE');

  static bool get useFake => pbUrl.isEmpty;
}
