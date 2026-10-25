import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../data/repositories.dart';

/// Manager chat with the agent: tool calls render as cards, any proposed
/// action gets an approval bar — the agent never edits the plan itself.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Msg>[];
  bool _busy = false;

  static const _suggestions = [
    'Ali cumartesi gelmezse ne olur?',
    'Bu hafta kim 45 saati aşıyor?',
    'Cumartesi akşamı kim çalışıyor?',
    'H5 ihlali ne demek?',
  ];

  @override
  void initState() {
    super.initState();
    _messages.add(_Msg(
      'Merhaba! Ben vardiya asistanıyım. Planı okuyabilirim, değişiklik '
      'önerilerini denetleyebilirim — ama planı yalnız senin onayınla değiştiririz.',
      fromAgent: true,
    ));
  }

  Future<void> _ask([String? preset]) async {
    final q = (preset ?? _controller.text).trim();
    if (q.isEmpty) return;
    _controller.clear();
    setState(() {
      _messages.add(_Msg(q, fromAgent: false));
      _busy = true;
    });
    await Future.delayed(const Duration(milliseconds: 650));

    if (!mounted) return;
    final session = ref.read(sessionProvider);
    final engine = EngineClient(token: session?.token ?? '');
    final plan = ref.read(currentPlanProvider).value;
    try {
      if (plan == null) throw ServerUnavailableException('plan yok');
      final data = await engine.agent(q, plan);
      setState(() => _messages.add(_Msg(
            data['answer']?.toString() ?? '(cevap yok)',
            fromAgent: true,
            action: (data['proposed_action'] as Map<String, dynamic>?)?['type'] != 'none'
                ? data['proposed_action'] as Map<String, dynamic>
                : null,
          )));
    } on ServerUnavailableException {
      setState(() => _messages.add(_Msg(_demoAnswer(q), fromAgent: true, tool: _demoTool(q))));
    } finally {
      if (mounted) setState(() => _busy = false);
      _scroll.animateTo(
        _scroll.position.maxScrollExtent + 200,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _demoAnswer(String q) {
    final ql = q.toLowerCase();
    if (ql.contains('cumartesi') && ql.contains('kim')) {
      return 'Cumartesi gece etkinlik var: gece ekibi Ali, Can, Ece, Mert ve Elif. '
          'Gündüz kadrosunda 19 kişi var, kasa iki noktada açık.';
    }
    if (ql.contains('45') || ql.contains('saat')) {
      return 'Bu hafta kimse 45 saati aşmıyor. En yüksek: Ali 45,0 sa (38 saat sezon '
          'fazla mesaisi birikmiş, tavan 270).';
    }
    if (ql.contains('gelmezse') || ql.contains('ne olur')) {
      return 'Simülasyona göre Ali cumartesi gelmezse alt kat kapsaması 9 saat düşer; '
          'maliyet etkisi ~9.000 ₺. Can devreye girerse etki ~2.100 ₺\'ye iner.';
    }
    if (ql.contains('h5')) {
      return 'H5: günlük çalışma 11 saati aşamaz (7,5 + en çok 3 saat fazla mesai). '
          'Denetçi bu kuralı çiğneyen planı yayımlamaz.';
    }
    return 'Demo modunda kısıtlı cevap veriyorum; canlı sunucu ile tüm araçlara '
        '(plan okuma, saat sorgulama, what-if) bağlanırım.';
  }

  ({String tool, String result}) _demoTool(String q) {
    if (q.toLowerCase().contains('gelmezse')) {
      return (tool: 'what_if', result: 'coverage -9h · delta ≈ +9.000 ₺');
    }
    if (q.toLowerCase().contains('45') || q.toLowerCase().contains('saat')) {
      return (tool: 'employee_hours', result: 'Ali 45.0h · Emre 46.5h*');
    }
    return (tool: 'who_is_working', result: '19 kişi · gece ekibi 5');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length + (_busy ? 1 : 0),
            itemBuilder: (context, i) {
              if (i == _messages.length) return const _Typing();
              return _bubble(context, _messages[i]);
            },
          ),
        ),
        if (_messages.length <= 1)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final s in _suggestions)
                  ActionChip(
                    label: Text(s, style: const TextStyle(fontSize: 10.5)),
                    backgroundColor: V.teal.withValues(alpha: .10),
                    side: BorderSide(color: V.teal.withValues(alpha: .3)),
                    onPressed: () => _ask(s),
                  ),
              ],
            ),
          ),
        _composer(context),
      ],
    );
  }

  Widget _bubble(BuildContext context, _Msg m) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: m.fromAgent ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: const BoxConstraints(maxWidth: 560),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: m.fromAgent
              ? null
              : V.brandGradient,
          color: m.fromAgent
              ? (dark ? Colors.white.withValues(alpha: .05) : Colors.white)
              : null,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: m.fromAgent ? const Radius.circular(4) : const Radius.circular(16),
            bottomRight: m.fromAgent ? const Radius.circular(16) : const Radius.circular(4),
          ),
          border: m.fromAgent
              ? Border.all(color: dark ? Colors.white.withValues(alpha: .09) : const Color(0xFFE3EAF4))
              : null,
          boxShadow: [
            BoxShadow(
              color: m.fromAgent
                  ? Colors.black.withValues(alpha: .16)
                  : V.teal.withValues(alpha: .22),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (m.tool != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: V.violet.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: V.violet.withValues(alpha: .4)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.build_circle_outlined, size: 12, color: V.violet),
                    const SizedBox(width: 5),
                    Text('araç: ${m.tool!.tool} → ${m.tool!.result}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: V.violet)),
                  ],
                ),
              ),
            ],
            Text(
              m.text,
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                color: m.fromAgent
                    ? Theme.of(context).colorScheme.onSurface
                    : const Color(0xFF06251F),
                fontWeight: m.fromAgent ? FontWeight.w500 : FontWeight.w600,
              ),
            ),
            if (m.action != null) ...[
              const SizedBox(height: 10),
              _ProposalBar(action: m.action!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _composer(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF0E1626)
            : Colors.white,
        border: Border(
          top: BorderSide(color: Theme.of(context).dividerColor),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              onSubmitted: (_) => _ask(),
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'örn. Ali cumartesi gelmezse ne olur?',
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            decoration: BoxDecoration(
              gradient: V.brandGradient,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: V.teal.withValues(alpha: .35), blurRadius: 10)],
            ),
            child: IconButton(
              onPressed: _busy ? null : () => _ask(),
              icon: const Icon(Icons.arrow_upward_rounded, color: Color(0xFF06251F)),
            ),
          ),
        ],
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .05),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(Icons.circle,
                    size: 6, color: V.teal.withValues(alpha: .8)),
              ),
            const SizedBox(width: 6),
            const Text('asistan düşünüyor…',
                style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
          ],
        ),
      ),
    );
  }
}

class _ProposalBar extends StatelessWidget {
  final Map<String, dynamic> action;
  const _ProposalBar({required this.action});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: V.sunsetGradient,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.fact_check_outlined, size: 16, color: Color(0xFF2A1205)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Öneri: ${action['summary'] ?? 'işlem'}',
              style: const TextStyle(
                  fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF2A1205)),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              backgroundColor: const Color(0xFF2A1205),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
            ),
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Onaylandı: ${action['summary']}'))),
            child: const Text('UYGULA'),
          ),
        ],
      ),
    );
  }
}

class _Msg {
  final String text;
  final bool fromAgent;
  final Map<String, dynamic>? action;
  final ({String tool, String result})? tool;
  _Msg(this.text, {required this.fromAgent, this.action, this.tool});
}
