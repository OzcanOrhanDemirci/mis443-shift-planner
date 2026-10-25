import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/mock_data.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

/// Manager overview: KPI hero cards with sparklines, week strip, live
/// alerts and quick actions (plan / requests / assistant).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.maybeWhen(
      data: (week) => week == null
          ? const _OfflineView()
          : _DashboardBody(week: week),
      orElse: () => const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  final WeeklyPlan week;
  const _DashboardBody({required this.week});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final metrics =
        (week.evaluation?['metrics'] as Map<String, dynamic>?) ?? const {};
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _heroRow(context, metrics),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: _weekStripCard(context)),
            const SizedBox(width: 14),
            Expanded(flex: 4, child: _alertsCard(context)),
          ],
        ),
        const SizedBox(height: 14),
        _quickActions(context, ref),
      ],
    );
  }

  Widget _heroRow(BuildContext context, Map<String, dynamic> m) {
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth > 900;
      final cards = [
        _KpiCard(
          label: 'Haftalık maliyet',
          value: (m['objective_try'] as num?)?.toDouble() ?? 0,
          suffix: ' ₺',
          decimals: 0,
          formatK: true,
          delta: -69,
          deltaGood: true,
          series: MockOrg.kpiObjective,
          color: V.teal,
          icon: Icons.payments_outlined,
        ),
        _KpiCard(
          label: 'Eksik personel saati',
          value: (m['understaffed_hours'] as num?)?.toDouble() ?? 0,
          suffix: ' sa',
          delta: -100,
          deltaGood: true,
          series: MockOrg.kpiUnderstaffed,
          color: V.sky,
          icon: Icons.group_off_outlined,
        ),
        _KpiCard(
          label: 'Fazla mesai',
          value: (m['overtime_hours'] as num?)?.toDouble() ?? 0,
          suffix: ' sa',
          delta: -57,
          deltaGood: true,
          series: MockOrg.kpiOvertime,
          color: V.amber,
          icon: Icons.more_time_outlined,
        ),
        _KpiCard(
          label: 'Yasal ihlal',
          value: (m['legal_violations'] as num?)?.toDouble() ?? 0,
          suffix: '',
          delta: -100,
          deltaGood: true,
          series: const [15, 12, 10, 8, 6, 3, 1, 0],
          color: V.green,
          icon: Icons.verified_user_outlined,
        ),
      ];
      if (wide) {
        return Row(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              Expanded(child: cards[i]),
              if (i < cards.length - 1) const SizedBox(width: 14),
            ],
          ],
        );
      }
      return Column(children: [for (final k in cards) ...[k, const SizedBox(height: 12)]]);
    });
  }

  Widget _weekStripCard(BuildContext context) {
    final days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    final dayTypes = [
      ('Hafta içi', V.sky), ('Hafta içi', V.sky), ('Hafta içi', V.sky),
      ('Hafta içi', V.sky), ('Hafta içi', V.sky),
      ('Hafta sonu', V.amber), ('Etkinlik+İzin', V.violet),
    ];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Bu hafta · 13-19 Temmuz'),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Container(
                    margin: EdgeInsets.only(right: i < 6 ? 8 : 0),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: dayTypes[i].$2.withValues(alpha: .10),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: dayTypes[i].$2.withValues(alpha: .35)),
                    ),
                    child: Column(
                      children: [
                        Text(days[i],
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        const SizedBox(height: 3),
                        Text(dayTypes[i].$1,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 8.5, color: dayTypes[i].$2, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const StatusPill('18 etkinlik gecesi yok', color: V.sky, icon: Icons.event_available),
              const SizedBox(width: 8),
              StatusPill('1 gece ekibi', color: V.violet, icon: Icons.nightlight_round, ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _alertsCard(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SectionLabel('Canlı akış'),
              const Spacer(),
              Icon(Icons.sensors, size: 14, color: V.teal.withValues(alpha: .8)),
              const SizedBox(width: 4),
              Text('canlı',
                  style: TextStyle(fontSize: 10.5, color: V.teal.withValues(alpha: .8), fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 10),
          for (final a in MockOrg.alerts.take(4)) ...[
            _AlertTile(alert: a),
            if (a != MockOrg.alerts.take(4).last)
              Divider(height: 10, color: Theme.of(context).dividerColor),
          ],
        ],
      ),
    );
  }

  Widget _quickActions(BuildContext context, WidgetRef ref) {
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Hızlı işlemler'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ActionChip(
                icon: Icons.auto_awesome,
                label: 'Planı oluştur (GA)',
                gradient: V.brandGradient,
                onTap: () => _toast(context, 'Canlı sunucu gerektirir — kurulumdan sonra aktif.'),
              ),
              _ActionChip(
                icon: Icons.forum_outlined,
                label: 'Talep işle',
                onTap: () => _toast(context, 'Talepler sekmesinden mesajı yapıştırın.'),
              ),
              _ActionChip(
                icon: Icons.smart_toy_outlined,
                label: 'Asistana sor',
                onTap: () => _toast(context, 'Asistan sekmesi demo modunda şablon cevap verir.'),
              ),
              _ActionChip(
                icon: Icons.file_download_outlined,
                label: 'Haftayı dışa aktar',
                onTap: () => _toast(context, 'PDF/Excel dışa aktarma kurulumdan sonra.'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final double value;
  final String suffix;
  final int decimals;
  final bool formatK;
  final int delta;
  final bool deltaGood;
  final List<double> series;
  final Color color;
  final IconData icon;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.suffix,
    this.decimals = 0,
    this.formatK = false,
    required this.delta,
    required this.deltaGood,
    required this.series,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final shown = formatK && value >= 1000 ? value / 1000 : value;
    final shownText = formatK && value >= 1000
        ? '${shown.toStringAsFixed(1)}K'
        : value.toStringAsFixed(decimals);
    return GlassCard(
      glow: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: color),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: (deltaGood ? V.green : V.rose).withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(deltaGood ? Icons.trending_down : Icons.trending_up,
                        size: 11, color: deltaGood ? V.green : V.rose),
                    const SizedBox(width: 3),
                    Text('$delta%',
                        style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: deltaGood ? V.green : V.rose)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AnimatedNumber(
            double.parse(shownText.replaceAll('K', '')),
            suffix: formatK && value >= 1000 ? 'K$suffix' : suffix,
            decimals: formatK && value >= 1000 ? 1 : decimals,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -1,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Sparkline(values: series, color: color),
        ],
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  final DemoAlert alert;
  const _AlertTile({required this.alert});

  @override
  Widget build(BuildContext context) {
    final (color, icon) = switch (alert.kind) {
      'ok' => (V.green, Icons.check_circle_outline),
      'info' => (V.sky, Icons.info_outline),
      'warn' => (V.amber, Icons.warning_amber_rounded),
      _ => (V.violet, Icons.chat_bubble_outline),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(alert.title,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              const SizedBox(height: 1),
              Text(alert.body,
                  style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .65))),
            ],
          ),
        ),
      ],
    );
  }
}

class _ActionChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Gradient? gradient;
  final VoidCallback onTap;

  const _ActionChip({required this.icon, required this.label, this.gradient, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: gradient,
            color: gradient == null
                ? (dark ? Colors.white.withValues(alpha: .06) : Colors.black.withValues(alpha: .04))
                : null,
            borderRadius: BorderRadius.circular(12),
            border: gradient == null
                ? Border.all(color: dark ? Colors.white.withValues(alpha: .1) : const Color(0xFFE3EAF4))
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 15,
                    color: gradient == null ? V.teal : const Color(0xFF06251F)),
                const SizedBox(width: 8),
                Text(label,
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: gradient == null
                            ? Theme.of(context).colorScheme.onSurface
                            : const Color(0xFF06251F))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OfflineView extends StatelessWidget {
  const _OfflineView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, size: 52, color: Theme.of(context).disabledColor),
          const SizedBox(height: 10),
          Text('Sunucuya ulaşılamıyor', style: Theme.of(context).textTheme.titleMedium),
          const Text('Son yayımlanmış plan salt okunur önbellekte.'),
        ],
      ),
    );
  }
}
