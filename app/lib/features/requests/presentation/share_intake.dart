import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router.dart';

/// Text shared into the app from WhatsApp (Android ACTION_SEND text/plain),
/// waiting to become a new request. MainActivity.kt is the other end.
final sharedTextProvider = NotifierProvider<SharedText, String?>(SharedText.new);

class SharedText extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
  String? take() {
    final v = state;
    state = null;
    return v;
  }
}

const _channel = MethodChannel('vardiya/share');

/// Wires the share channel once at start-up.
final shareIntakeProvider = Provider<void>((ref) {
  if (!Platform.isAndroid) return;
  void receive(String? text) {
    if (text == null || text.trim().isEmpty) return;
    ref.read(sharedTextProvider.notifier).set(text.trim());
    ref.read(routerProvider).go('/talepler?yeni=1');
  }

  _channel.setMethodCallHandler((call) async {
    if (call.method == 'sharedText') receive(call.arguments as String?);
  });
  _channel.invokeMethod<String>('initialText').then(receive, onError: (_) {});
});
