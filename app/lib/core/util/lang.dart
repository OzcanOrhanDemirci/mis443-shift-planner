/// The language on screen, for texts that are made where there is no
/// widget to ask: error messages of the data layer, position names of the
/// club, the facts sent to the engine. Set by the locale provider.
library;

import 'dart:ui' show Locale;

import '../../l10n/app_localizations.dart';

abstract final class AppLang {
  static String code = 'tr';

  static bool get en => code == 'en';

  /// The app's texts in the language on screen.
  static L10n get l10n => lookupL10n(Locale(code));
}
