import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/mock_data.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

/// 45-hour contract bars + the 270-hour season-overtime ring per person.
class HoursScreen extends ConsumerWidget {
  const HoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.maybeWhen(
      data: (week) => week == null
          ? const Center(child: Text('Plan yok'))
          : _HoursBody(week: week),
      orElse: () => const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
    );
  }
}

class _HoursBody extends ConsumerWidget {
  final WeeklyPlan week;
  const _HoursBody({required this.week});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final employees = ref.watch(employeesProvider).value ?? MockOrg.employees;
    final planned = employees.where((e) => e.id != 'e01').toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    final hours = <String, double>{};
    final ot = <String, double>{};
    for (final a in week.assignments) {
      if (a.working) {
        hours[a.employeeId] = (hours[a.employeeId] ?? 0) + 7.5;
        ot[a.employeeId] = (ot[a.employeeId] ?? 0) + a.overtimeH;
      }
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: planned.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) return _summary(context, hours);
        final e = planned[i - 1];
        final h = (hours[e.id] ?? 0) + (ot[e.id] ?? 0);
        final season = MockOrg.seasonOvertime[e.id] ?? 0.0;
        return _HoursTile(
          employee: e,
          weekly: h,
          weeklyOt: ot[e.id] ?? 0,
          seasonOt: season,
        );
      },
    );
  }

  Widget _summary(BuildContext context, Map<String, double> hours) {
    final values = hours.values;
    final max = values.isEmpty ? 0.0 : values.reduce(math.max);
    final over45 = values.where((v) => v > 45).length;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionLabel('Haftalık saat dengesi'),
                SizedBox(height: 6),
                Text('45 sa sözleşme · 52 sa uyarı · 270 sa sezon tavanı',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          _SummaryStat(value: max, label: 'en yüksek', color: max > 45 ? V.rose : V.teal),
          const SizedBox(width: 12),
          _SummaryStat(value: over45.toDouble(), label: '45+ kişi', color: over45 > 0 ? V.amber : V.green),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final double value;
  final String label;
  final Color color;
  const _SummaryStat({required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Column(
        children: [
          Text(value.toStringAsFixed(0),
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: color)),
          Text(label, style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _HoursTile extends StatelessWidget {
  final EmployeeInfo employee;
  final double weekly;
  final double weeklyOt;
  final double seasonOt;
  const _HoursTile({
    required this.employee,
    required this.weekly,
    required this.weeklyOt,
    required this.seasonOt,
  });

  @override
  Widget build(BuildContext context) {
    final color = weekly > 45 ? V.rose : weekly >= 43 ? V.amber : V.teal;
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          InitialAvatar(employee.name, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(employee.name,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    const SizedBox(width: 8),
                    if (weeklyOt > 0) StatusPill('+$weeklyOt sa fm', color: V.amber),
                    const Spacer(),
                    Text(
                      '${weekly.toStringAsFixed(1)} / 45 sa',
                      style: TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 12.5, color: color),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: SizedBox(
                    height: 7,
                    child: LinearProgressIndicator(
                      value: (weekly / 55).clamp(0.0, 1.0),
                      minHeight: 7,
                      backgroundColor: Colors.white.withValues(alpha: .07),
                      color: color,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        value: (seasonOt / 270).clamp(0.0, 1.0),
                        strokeWidth: 2.6,
                        strokeCap: StrokeCap.round,
                        color: seasonOt > 200 ? V.rose : V.violet,
                        backgroundColor: Colors.white.withValues(alpha: .08),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'sezon FM ${seasonOt.toStringAsFixed(0)} / 270 sa',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .55)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
