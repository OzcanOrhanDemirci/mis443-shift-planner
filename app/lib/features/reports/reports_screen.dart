import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories.dart';

/// Reports: the product-facing subset of §9.3 metrics for the current week
/// plus season accumulation (reads the evaluation stored with the plan).
class ReportsScreen extends ConsumerWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (week) {
        final ev = week?.evaluation?['metrics'] as Map<String, dynamic>?;
        if (week == null) return const Center(child: Text('Plan yok'));
        if (ev == null) {
          return const Center(child: Text('Bu plan için değerlendirme yok.'));
        }
        final rows = <(String, String)>[
          ('Yasal ihlal', '${ev['legal_violations'] ?? 0}'),
          ('İşletme ihlali', '${ev['operational_violations'] ?? 0}'),
          ('Eksik personel saati', '${ev['understaffed_hours'] ?? '-'}'),
          ('Fazla mesai saati', '${ev['overtime_hours'] ?? '-'}'),
          ('Patron kasa saati', '${ev['owner_cash_hours'] ?? '-'}'),
          ('En yüksek haftalık saat', '${ev['max_weekly_hours'] ?? '-'}'),
          ('Toplam TL eşdeğeri', '${ev['objective_try'] ?? '-'}'),
          ('Gerçek maliyet (TL)', '${ev['real_cost_try'] ?? '-'}'),
        ];
        return ListView(
          children: [
            for (final (label, value) in rows)
              ListTile(title: Text(label), trailing: Text(value)),
          ],
        );
      },
    );
  }
}
