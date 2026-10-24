import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories.dart';

/// Requests: free text or WhatsApp share (Android ACTION_SEND prefills the
/// box), parsed fields shown, manager can correct; checker + repair + explain
/// appear on approval flow (plan §12-5).
class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  Map<String, dynamic>? _parsed;
  String? _error;

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _parsed = null;
    });
    final session = ref.read(sessionProvider);
    final engine = EngineClient(token: session?.token ?? '');
    try {
      final pr = await engine.parseRequest(text, 'ben');
      setState(() => _parsed = {
            'intent': pr.intent,
            'employee': pr.employee,
            'tarih': pr.resolvedDates.join(', '),
            'vardiya': pr.shift ?? '-',
            'netleştirme': pr.needsClarification
                ? (pr.clarificationQuestion ?? 'yöneticiye sorulacak')
                : '-',
          });
    } on ServerUnavailableException catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Talep', style: Theme.of(context).textTheme.titleLarge),
          const Text(
              'Serbest metin yaz ya da Android\'de WhatsApp\'tan "Paylaş" ile gönder.'),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'örn. abi yarın gelemiyorum annem hastanede',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _busy ? null : _send,
            child: _busy
                ? const SizedBox(height: 18, width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Gönder'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          if (_parsed != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Çözümlenen talep',
                        style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 6),
                    for (final e in _parsed!.entries)
                      Text('${_label(e.key)}: ${e.value}'),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _label(String k) => switch (k) {
        'intent' => 'Niyet',
        'employee' => 'Çalışan',
        'tarih' => 'Tarih',
        'vardiya' => 'Vardiya',
        _ => 'Netleştirme',
      };
}
