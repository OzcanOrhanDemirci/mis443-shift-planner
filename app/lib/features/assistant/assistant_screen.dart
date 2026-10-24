import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories.dart';

/// Manager chat with the agent. Tool answers arrive as cards; any proposed
/// action shows an "Uygula" button (approval) — the agent never edits the
/// plan itself (plan §12-6).
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _controller = TextEditingController();
  final _messages = <_Msg>[];
  bool _busy = false;

  Future<void> _ask() async {
    final q = _controller.text.trim();
    if (q.isEmpty) return;
    _controller.clear();
    setState(() {
      _messages.add(_Msg(q, true));
      _busy = true;
    });
    final session = ref.read(sessionProvider);
    final engine = EngineClient(token: session?.token ?? '');
    final plan = ref.read(currentPlanProvider).value;
    try {
      if (plan == null) throw ServerUnavailableException('plan yok');
      final data = await engine.agent(q, plan);
      setState(() => _messages.add(_Msg(
            data['answer']?.toString() ?? '(cevap yok)',
            false,
            action: data['proposed_action'] as Map<String, dynamic>?,
          )));
    } on ServerUnavailableException catch (e) {
      setState(() =>
          _messages.add(_Msg('Asistan şu an kullanılamıyor (${e.message})', false)));
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: _messages.length,
            itemBuilder: (context, i) => _bubble(_messages[i]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: const InputDecoration(
                      hintText: 'örn. Ali cumartesi gelmezse ne olur?'),
                  onSubmitted: (_) => _ask(),
                ),
              ),
              IconButton(
                onPressed: _busy ? null : _ask,
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bubble(_Msg m) {
    return Align(
      alignment: m.user ? Alignment.centerRight : Alignment.centerLeft,
      child: Card(
        color: m.user ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.text),
              if (m.action != null && m.action!['type'] != 'none') ...[
                const SizedBox(height: 6),
                FilledButton.tonal(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Onaylandı: ${m.action!['summary']}'))),
                  child: const Text('Uygula'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Msg {
  final String text;
  final bool user;
  final Map<String, dynamic>? action;
  _Msg(this.text, this.user, {this.action});
}
