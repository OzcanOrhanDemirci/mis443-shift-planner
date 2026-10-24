import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/repositories.dart';

/// Employee view: my week, my hours, my requests, incoming swap asks
/// (plan §12-9).
class EmployeeHome extends ConsumerWidget {
  const EmployeeHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (week) {
        if (week == null) return const Center(child: Text('Plan yok'));
        final mine = <Assignment>[];
        double hours = 0;
        // demo: first non-owner employee row
        final byEmp = week.byEmployee();
        final myId = (byEmp.keys.toList()..sort()).firstOrNull ?? 'e01';
        for (final a in byEmp[myId] ?? <Assignment>[]) {
          mine.add(a);
          if (a.working) hours += 7.5 + a.overtimeH;
        }
        return ListView(
          children: [
            ListTile(
              title: const Text('Bu haftaki saatim'),
              trailing: Text('${hours.toStringAsFixed(1)} sa / 45',
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            const Divider(),
            for (final a in mine)
              ListTile(
                title: Text(_dayName(a.date.weekday)),
                subtitle: Text(a.working
                    ? '${a.shift == 'MORNING' ? 'Sabah' : a.shift == 'EVENING' ? 'Akşam' : 'Gece'} · ${a.position ?? ''}'
                    : (a.shift == 'OFF' ? 'Haftalık izin' : 'Raporlu')),
                leading: Icon(a.working ? Icons.work : Icons.beach_access),
              ),
          ],
        );
      },
    );
  }
}

String _dayName(int weekday) => switch (weekday) {
      1 => 'Pazartesi',
      2 => 'Salı',
      3 => 'Çarşamba',
      4 => 'Perşembe',
      5 => 'Cuma',
      6 => 'Cumartesi',
      _ => 'Pazar',
    };
