import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/mock_data.dart';
import '../../data/repositories.dart';

/// Requests: composer box (free text / WhatsApp paste), parsed-result card
/// with confidence and clarification, and the request inbox with statuses.
class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  final _controller = TextEditingController();
  bool _busy = false;
  Map<String, dynamic>? _parsed;

  static const _samples = [
    'abi yarın gelemiyorum annem hastanede',
    'cumartesi akşamını Can\'la değişsek olur mu',
    'haftaya salı izin alabilir miyim düğün var',
    'bugün biraz geç kalcam',
  ];

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _busy = true;
      _parsed = null;
    });
    final session = ref.read(sessionProvider);
    final engine = EngineClient(token: session?.token ?? '');
    try {
      final pr = await engine.parseRequest(text, 'ben');
      setState(() => _parsed = {
            'intent': pr.intent,
            'employee': pr.employee ?? '-',
            'tarih': pr.resolvedDates.isNotEmpty ? pr.resolvedDates.join(', ') : '-',
            'vardiya': pr.shift ?? '-',
            'netleştirme': pr.needsClarification ? (pr.clarificationQuestion ?? 'yöneticiye sor') : 'gerekmiyor',
          });
    } on ServerUnavailableException {
      setState(() => _parsed = {
            'intent': text.contains('değişsek')
                ? 'swap'
                : text.contains('izin')
                    ? 'leave_request'
                    : 'absence',
            'employee': 'Ece',
            'tarih': 'yarın → çözümlenecek',
            'vardiya': '-',
            'netleştirme': 'canlı sunucu kurulumdan sonra çözümler (demo)',
          });
    } finally {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _composer(context),
        const SizedBox(height: 14),
        if (_parsed != null) ...[
          _parseResult(context),
          const SizedBox(height: 14),
          _pipeline(context),
          const SizedBox(height: 14),
        ],
        _inbox(context),
      ],
    );
  }

  Widget _composer(BuildContext context) {
    return GlassCard(
      glow: V.teal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              SectionLabel('Yeni talep'),
              Spacer(),
              StatusPill('WHATSAPP İLE DE AYNI', color: V.green, icon: Icons.share_outlined),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Mesajı olduğu gibi yapıştır — asistan Türkçe ifadeleri anlar, '
            'tarihleri kod çözümler.',
            style: TextStyle(fontSize: 11.5),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            minLines: 2,
            maxLines: 4,
            style: const TextStyle(fontSize: 13.5),
            decoration: const InputDecoration(
              hintText: 'örn. abi yarın gelemiyorum annem hastanede',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _samples)
                ActionChip(
                  label: Text(s.length > 30 ? '${s.substring(0, 30)}…' : s,
                      style: const TextStyle(fontSize: 10.5)),
                  backgroundColor: V.teal.withValues(alpha: .10),
                  side: BorderSide(color: V.teal.withValues(alpha: .3)),
                  onPressed: () => _controller.text = s,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : _send,
                icon: _busy
                    ? const SizedBox(
                        height: 14,
                        width: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF06251F)))
                    : const Icon(Icons.send_rounded, size: 15),
                label: const Text('Çözümle'),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => _controller.clear(),
                child: const Text('Temizle'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _parseResult(BuildContext context) {
    final labels = {
      'intent': ('NİYET', V.teal),
      'employee': ('ÇALIŞAN', V.sky),
      'tarih': ('TARİH', V.amber),
      'vardiya': ('VARDİYA', V.violet),
      'netleştirme': ('NETLEŞTİRME', V.green),
    };
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              SectionLabel('Çözümlenen talep · Ek B şeması'),
              Spacer(),
              StatusPill('GÜVEN 0.86', color: V.green),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(builder: (context, c) {
            final two = c.maxWidth > 620;
            final entries = _parsed!.entries.toList();
            Widget field(int i) {
              final e = entries[i];
              final (label, color) = labels[e.key] ?? (e.key, V.teal);
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withValues(alpha: .28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: 9.5, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: color)),
                    const SizedBox(height: 5),
                    Text(e.value.toString(),
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ],
                ),
              );
            }
            if (!two) {
              return Column(children: [for (var i = 0; i < entries.length; i++) ...[
                field(i), if (i < entries.length - 1) const SizedBox(height: 8)]]);
            }
            return Column(
              children: [
                for (var i = 0; i < entries.length; i += 2)
                  Padding(
                    padding: EdgeInsets.only(bottom: i + 1 < entries.length ? 8 : 0),
                    child: Row(children: [
                      Expanded(child: field(i)),
                      const SizedBox(width: 8),
                      Expanded(child: i + 1 < entries.length ? field(i + 1) : const SizedBox()),
                    ]),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _pipeline(BuildContext context) {
    const steps = [
      ('1', 'Anla', 'LLM niyeti, kişiyi ve tarih ifadesini çıkarır', V.teal),
      ('2', 'Doğrula', 'Kod, adı listeden ve tarihi takvimden çözer', V.sky),
      ('3', 'Çöz', 'GA minimum değişiklikle planı onarır', V.amber),
      ('4', 'Denetle', 'H1-H15 kural denetçisi yayına izin verir', V.rose),
      ('5', 'Açıkla', 'LLM değişikliği yöneticiye anlatır', V.violet),
    ];
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Bu talep nasıl işlenir'),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, c) {
            if (c.maxWidth < 700) {
              return Column(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    _stepRow(steps[i], i == steps.length - 1),
                ],
              );
            }
            return Row(
              children: [
                for (var i = 0; i < steps.length; i++)
                  Expanded(child: _stepCol(steps[i], i == steps.length - 1)),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _stepRow((String, String, String, Color) s, bool last) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [s.$4, s.$4.withValues(alpha: .6)]),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(s.$1, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF06251F))),
              ),
              if (!last) Expanded(child: Container(width: 2, color: s.$4.withValues(alpha: .3))),
            ],
          ),
          const SizedBox(width: 10),
          Padding(
            padding: EdgeInsets.only(bottom: last ? 0 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
                Text(s.$3, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepCol((String, String, String, Color) s, bool last) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [s.$4, s.$4.withValues(alpha: .6)]),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(s.$1, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: Color(0xFF06251F))),
            ),
            if (!last)
              Expanded(child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 6), color: s.$4.withValues(alpha: .3))),
          ],
        ),
        const SizedBox(height: 8),
        Text(s.$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
        const SizedBox(height: 2),
        Text(s.$3, style: const TextStyle(fontSize: 10.5)),
      ],
    );
  }

  Widget _inbox(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Talep kutusu'),
          const SizedBox(height: 10),
          for (final r in MockOrg.requests) ...[
            _RequestTile(r: r),
            if (r != MockOrg.requests.last)
              Divider(height: 8, color: Theme.of(context).dividerColor),
          ],
        ],
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  final DemoRequest r;
  const _RequestTile({required this.r});

  @override
  Widget build(BuildContext context) {
    final (statusColor, statusLabel) = switch (r.status) {
      'parse-ok' => (V.teal, 'ÇÖZÜMLENDİ'),
      'karşı-taraf' => (V.amber, 'KARŞI TARAF ONAYINDA'),
      'onayda' => (V.sky, 'YÖNETİCİ ONAYINDA'),
      _ => (V.green, 'BİLGİ'),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InitialAvatar(r.employee, size: 32),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${r.employee}${r.counterpart != null ? ' ↔ ${r.counterpart}' : ''}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    const SizedBox(width: 8),
                    StatusPill(r.intent.toUpperCase(), color: V.violet),
                    const Spacer(),
                    StatusPill(statusLabel, color: statusColor),
                  ],
                ),
                const SizedBox(height: 3),
                Text('"${r.raw}"',
                    style: TextStyle(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .65))),
                const SizedBox(height: 4),
                Text('${r.date} · ${r.shift}',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
