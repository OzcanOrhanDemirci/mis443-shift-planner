import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

const _dayLabels = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

/// Weekly plan grid: employees x 7 days, S/A/G/İzin/Rapor with position;
/// "Planı oluştur (GA)" calls the engine (manager only).
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    final session = ref.watch(sessionProvider);
    return plan.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Hata: $e')),
      data: (week) {
        if (week == null) return const _OfflineHint();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Hafta: ${_fmt(week.weekStart)} · '
                      '${week.status == 'published' ? 'yayımlanmış' : 'taslak'}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (session?.isManager ?? false)
                    FilledButton.tonal(
                      onPressed: () => _generate(context, ref, week.weekStart),
                      child: const Text('Planı oluştur (GA)'),
                    ),
                ],
              ),
            ),
            Expanded(child: _Grid(week: week)),
          ],
        );
      },
    );
  }

  Future<void> _generate(BuildContext context, WidgetRef ref, DateTime weekStart) async {
    final repo = ref.read(repositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.generateWeek(weekStart);
      ref.invalidate(currentPlanProvider);
      messenger.showSnackBar(
          const SnackBar(content: Text('Yeni plan oluşturuldu (taslak)')));
    } on ServerUnavailableException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Sunucuya ulaşılamadı: $e')));
    }
  }
}

class _Grid extends StatelessWidget {
  final WeeklyPlan week;
  const _Grid({required this.week});

  @override
  Widget build(BuildContext context) {
    final byEmp = week.byEmployee();
    final empIds = byEmp.keys.toList()..sort();
    return Scrollbar(
      child: ListView.builder(
        itemCount: empIds.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Row(
              children: [
                const SizedBox(
                    width: 110,
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: Text('Çalışan',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    )),
                ..._dayLabels.map((d) => Expanded(
                      child: Text(d,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    )),
              ],
            );
          }
          final id = empIds[index - 1];
          final cells = List<Assignment?>.filled(7, null);
          for (final a in byEmp[id]!) {
            final d = a.date.difference(week.weekStart).inDays;
            if (d >= 0 && d < 7) cells[d] = a;
          }
          return Row(
            children: [
              SizedBox(
                  width: 110,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Text(id, overflow: TextOverflow.ellipsis),
                  )),
              ...cells.map((a) => Expanded(child: _Cell(assignment: a))),
            ],
          );
        },
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  final Assignment? assignment;
  const _Cell({this.assignment});

  @override
  Widget build(BuildContext context) {
    if (assignment == null) return const SizedBox(height: 44);
    final code = switch (assignment!.shift) {
      'MORNING' => 'S',
      'EVENING' => 'A',
      'NIGHT' => 'G',
      'OFF' => 'İzin',
      'LEAVE' => 'Rapor',
      _ => '?',
    };
    final color = AppColors.shifts[assignment!.shift] ?? Colors.grey;
    return Container(
      height: 44,
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(code,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          if (assignment!.position != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(assignment!.position!,
                  style: const TextStyle(fontSize: 8),
                  overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    );
  }
}

class _OfflineHint extends StatelessWidget {
  const _OfflineHint();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 48),
          const SizedBox(height: 8),
          Text('Sunucuya ulaşılamıyor',
              style: Theme.of(context).textTheme.titleMedium),
          const Text('Son yayımlanmış plan çevrimdışı okuma için önbellekte.'),
        ],
      ),
    );
  }
}

String _fmt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
