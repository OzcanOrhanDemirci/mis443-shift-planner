import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/design.dart';
import 'data/repositories.dart';
import 'features/auth/login_screen.dart';
import 'features/shell.dart';

void main() {
  runApp(const ProviderScope(child: VardiyaApp()));
}

class VardiyaApp extends ConsumerWidget {
  const VardiyaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return MaterialApp(
      title: 'Vardiya',
      debugShowCheckedModeBanner: false,
      theme: V.light(),
      darkTheme: V.dark(),
      themeMode: ThemeMode.dark,
      home: session == null ? const LoginScreen() : const HomeShell(),
    );
  }
}
