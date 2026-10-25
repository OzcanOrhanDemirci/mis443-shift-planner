import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

/// Weekly metrics with hand-painted charts (no chart dependency): the
/// 8-method comparison bars, weekly-hours distribution and the season
/// cumulative-overtime story.
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.maybeWhen(
      data: (week) => week == null
          ? const Center(child: Text('Plan yok'))
          : _ReportsBody(week: week),
      orElse: () => const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
    );
  }
}

class _ReportsBody extends StatelessWidget {
  final WeeklyPlan week;
  const _ReportsBody({required this.week});

  static const _methods = [
    ('Excel+WhatsApp', 16476128.0, V.rose),
    ('Açgözlü', 282575.0, V.sky),
    ('Tırmanma', 233346.0, V.sky),
    ('Tavlama', 233338.0, V.sky),
    ('GA', 246923.0, V.teal),
    ('CP-SAT', 372411.0, V.sky),
  ];

  static const _seasonOt = [3.0, 6.2, 9.0, 12.5, 16.0, 19.4, 23.0, 27.5];

  @override
  Widget build(BuildContext context) {
    final m = (week.evaluation?['metrics'] as Map<String, dynamic>?) ?? const {};
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _metricGrid(context, m),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  SectionLabel('Yöntem karşılaştırması · 200 simüle hafta'),
                  Spacer(),
                  StatusPill('AYNI DEĞERLENDİRİCİ', color: V.green),
                ],
              ),
              const SizedBox(height: 6),
              const Text('Haftalık TL eşdeğeri maliyet (log ölçek)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              SizedBox(
                height: 210,
                child: _MethodBars(methods: _methods),
              ),
              const SizedBox(height: 8),
              Text(
                'Algoritmik yöntemler bugünkü uygulamaya göre ~%98 daha düşük maliyet; '
                'tavlama/tırmanma GA\'yı küçük farkla geçiyor (D14 karar notu).',
                style: TextStyle(
                    fontSize: 10.5,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel('Sezon fazla mesai birikimi · Ali'),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 130,
                      child: _SeasonLine(values: _seasonOt, cap: 270),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              flex: 4,
              child: GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel('Gerçek para vs varsayım'),
                    const SizedBox(height: 10),
                    _moneyRow('Fazla mesai', 2133, V.amber),
                    _moneyRow('Gece primi', 6667, V.violet),
                    _moneyRow('Eksik personel (varsayım)', 0, V.sky),
                    const Divider(),
                    _moneyRow('Toplam gerçek', 8800, V.teal, bold: true),
                    const SizedBox(height: 6),
                    Text(
                      'Varsayıma dayalı cezalar raporlarda ayrı gösterilir.',
                      style: TextStyle(
                          fontSize: 10,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .55)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _moneyRow(String label, double value, Color color, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          ),
          Text(
            value == 0 ? '0 ₺' : '${value.toStringAsFixed(0)} ₺',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }

  Widget _metricGrid(BuildContext context, Map<String, dynamic> m) {
    final cells = <(String, String, Color, IconData)>[
      ('Yasal ihlal', '${m['legal_violations'] ?? 0}', V.green, Icons.verified_outlined),
      ('İşletme ihlali', '${m['operational_violations'] ?? 0}', V.green, Icons.business_outlined),
      ('Eksik personel', '${m['understaffed_hours'] ?? 0} sa', V.sky, Icons.group_off_outlined),
      ('Fazla mesai', '${m['overtime_hours'] ?? 0} sa', V.amber, Icons.more_time_outlined),
      ('Patron kasa', '${m['owner_cash_hours'] ?? 0} sa', V.violet, Icons.point_of_sale_outlined),
      ('En yüksek hafta', '${m['max_weekly_hours'] ?? 0} sa', V.teal, Icons.timer_outlined),
    ];
    return LayoutBuilder(builder: (context, c) {
      final perRow = c.maxWidth > 820 ? 6 : c.maxWidth > 520 ? 3 : 2;
      return Column(
        children: [
          for (var r = 0; r < cells.length; r += perRow)
            Padding(
              padding: EdgeInsets.only(bottom: r + perRow < cells.length ? 10 : 0),
              child: Row(
                children: [
                  for (var i = r; i < math.min(r + perRow, cells.length); i++) ...[
                    Expanded(child: _MetricCell(cell: cells[i])),
                    if (i != math.min(r + perRow, cells.length) - 1) const SizedBox(width: 10),
                  ],
                ],
              ),
            ),
        ],
      );
    });
  }
}

class _MetricCell extends StatelessWidget {
  final (String, String, Color, IconData) cell;
  const _MetricCell({required this.cell});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: cell.$3.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: cell.$3.withValues(alpha: .3)),
      ),
      child: Column(
        children: [
          Icon(cell.$4, size: 16, color: cell.$3),
          const SizedBox(height: 6),
          Text(cell.$2,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          const SizedBox(height: 2),
          Text(cell.$1,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// Horizontal log-scale bars for the method comparison.
class _MethodBars extends StatelessWidget {
  final List<(String, double, Color)> methods;
  const _MethodBars({required this.methods});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return CustomPaint(
      painter: _BarPainter(
        methods: methods,
        labelColor: dark ? const Color(0xFFB6C2D9) : const Color(0xFF42536E),
      ),
      size: Size(double.infinity, 210),
    );
  }
}

class _BarPainter extends CustomPainter {
  final List<(String, double, Color)> methods;
  final Color labelColor;
  _BarPainter({required this.methods, required this.labelColor});

  @override
  void paint(Canvas canvas, Size size) {
    if (methods.isEmpty) return;
    final rowH = size.height / methods.length;
    final labelW = size.width * .26;
    final barMax = size.width - labelW - 46;

    String fmt(double v) =>
        v >= 1000000 ? '${(v / 1000000).toStringAsFixed(1)}M' : '${(v / 1000).toStringAsFixed(0)}K';

    for (var i = 0; i < methods.length; i++) {
      final (name, value, color) = methods[i];
      final y = i * rowH + rowH / 2;

      final tp = TextPainter(
        text: TextSpan(
          text: name,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: labelColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: labelW - 8);
      tp.paint(canvas, Offset(0, y - tp.height / 2));

      // log scale so 16.5M and 233K coexist
      final logV = math.log(value);
      final logMin = math.log(methods.map((m) => m.$2).reduce(math.min));
      final logMax = math.log(methods.map((m) => m.$2).reduce(math.max));
      final frac = (logV - logMin) / (logMax - logMin);
      final barW = (0.08 + 0.92 * frac) * barMax;

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTWH(labelW, y - 9, barW, 18),
        const Radius.circular(9),
      );
      final paint = Paint()
        ..shader = LinearGradient(
          colors: [color, color.withValues(alpha: .55)],
        ).createShader(Rect.fromLTWH(labelW, y - 9, barW, 18));
      canvas.drawRRect(rrect, paint);

      final vp = TextPainter(
        text: TextSpan(
          text: fmt(value),
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      vp.paint(canvas, Offset(labelW + barW + 8, y - vp.height / 2));
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => old.methods != methods;
}

class _SeasonLine extends StatelessWidget {
  final List<double> values;
  final double cap;
  const _SeasonLine({required this.values, required this.cap});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SeasonPainter(values: values, cap: cap),
      size: Size(double.infinity, 130),
    );
  }
}

class _SeasonPainter extends CustomPainter {
  final List<double> values;
  final double cap;
  _SeasonPainter({required this.values, required this.cap});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = V.amber
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [V.amber.withValues(alpha: .3), V.amber.withValues(alpha: 0)],
      ).createShader(Offset.zero & size);

    final path = Path();
    final area = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - 6 - (size.height - 16) * values[i] / 60; // zoomed to 60h
      if (i == 0) {
        path.moveTo(x, y);
        area.moveTo(x, size.height);
      } else {
        path.lineTo(x, y);
        area.lineTo(x, y);
      }
    }
    area.lineTo(size.width, size.height);
    area.close();
    canvas.drawPath(area, fill);
    canvas.drawPath(path, paint);

    // last point marker
    final lastY = size.height - 6 - (size.height - 16) * values.last / 60;
    canvas.drawCircle(
        Offset(size.width, lastY), 4, Paint()..color = V.amber);
    final tp = TextPainter(
      text: TextSpan(
          text: '${values.last.toStringAsFixed(1)} sa',
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: V.amber)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(size.width - tp.width - 4, lastY - 16));

    final capTp = TextPainter(
      text: TextSpan(
          text: '270 sa yasal tavan',
          style: TextStyle(fontSize: 9, color: V.rose.withValues(alpha: .9))),
      textDirection: TextDirection.ltr,
    )..layout();
    capTp.paint(canvas, Offset(4, 2));
  }

  @override
  bool shouldRepaint(covariant _SeasonPainter old) => old.values != values;
}
