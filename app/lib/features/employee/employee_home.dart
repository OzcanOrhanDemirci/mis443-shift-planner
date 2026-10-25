import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/mock_data.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

/// Employee home: my week strip, hours gauge, my requests.
class EmployeeHome extends ConsumerWidget {
  const EmployeeHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.maybeWhen(
      data: (week) => week == null
          ? const Center(child: Text('Plan yok'))
          : _EmployeeBody(week: week),
      orElse: () => const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
    );
  }
}

class _EmployeeBody extends ConsumerWidget {
  final WeeklyPlan week;
  const _EmployeeBody({required this.week});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employees = ref.watch(employeesProvider).value ?? MockOrg.employees;
    final me = employees.firstWhere((e) => e.id == 'e16',
        orElse: () => employees.first); // demo: Ali
    final mine = week.assignments.where((a) => a.employeeId == me.id).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final hours = mine.fold<double>(
        0, (acc, a) => acc + (a.working ? 7.5 + a.overtimeH : 0));
    final season = MockOrg.seasonOvertime[me.id] ?? 0.0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GlassCard(
          glow: V.teal,
          child: Row(
            children: [
              InitialAvatar(me.name, size: 54),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Merhaba, ${me.name} 👋',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                    Text(
                      '${me.role} · ${week.status == 'published' ? 'Bu haftanın planı yayımlandı' : 'Plan taslakta'}',
                      style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)),
                    ),
                  ],
                ),
              ),
              const StatusPill('0 İHLAL', color: V.green, icon: Icons.verified_outlined),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Bu haftam'),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < mine.length; i++)
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i < 6 ? 8 : 0),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          gradient: mine[i].working
                              ? LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    V.shiftColor(mine[i].shift).withValues(alpha: .30),
                                    V.shiftColor(mine[i].shift).withValues(alpha: .12),
                                  ],
                                )
                              : null,
                          color: mine[i].working ? null : V.shiftColor(mine[i].shift).withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: V.shiftColor(mine[i].shift).withValues(alpha: .5)),
                        ),
                        child: Column(
                          children: [
                            Text(
                              V.shiftLabel(mine[i].shift),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: V.shiftColor(mine[i].shift),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _dayName(mine[i].date.weekday),
                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
                            ),
                            if (mine[i].position != null)
                              Text(
                                mine[i].position!.replaceAll('_', ' '),
                                style: TextStyle(
                                    fontSize: 7.5,
                                    color: V.shiftColor(mine[i].shift).withValues(alpha: .9)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _stat('$hours', 'saat / 45', hours > 45 ? V.rose : V.teal),
                  const SizedBox(width: 12),
                  _stat('${mine.where((a) => a.shift == 'OFF').length}', 'izin günü', V.sky),
                  const SizedBox(width: 12),
                  _stat(season.toStringAsFixed(0), 'sezon FM / 270', V.violet),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionLabel('Taleplerim'),
              const SizedBox(height: 8),
              for (final r in MockOrg.requests.take(2))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: V.violet),
                  title: Text('"${r.raw}"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                  subtitle: Text(r.status, style: const TextStyle(fontSize: 10.5)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stat(String value, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: .3)),
        ),
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: color)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

String _dayName(int weekday) => switch (weekday) {
      1 => 'Pzt',
      2 => 'Sal',
      3 => 'Çar',
      4 => 'Per',
      5 => 'Cum',
      6 => 'Cmt',
      _ => 'Paz',
    };
