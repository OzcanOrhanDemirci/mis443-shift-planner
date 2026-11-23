import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'core/config.dart';
import 'core/data/providers.dart';
import 'core/theme/theme.dart';
import 'features/requests/presentation/share_intake.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  if (AppConfig.demoAs.isNotEmpty) {
    try {
      await container.read(backendProvider).signIn(AppConfig.demoAs, AppConfig.demoPassword);
    } catch (_) {
      // Falls back to the sign-in screen.
    }
  }
  runApp(UncontrolledProviderScope(container: container, child: const VardiyaApp()));
}

class VardiyaApp extends ConsumerWidget {
  const VardiyaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    ref.watch(shareIntakeProvider);
    return MaterialApp.router(
      title: 'Vardiya',
      debugShowCheckedModeBanner: false,
      theme: hasirTheme(),
      routerConfig: router,
      locale: ref.watch(appLocaleProvider),
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
