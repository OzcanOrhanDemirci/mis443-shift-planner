import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/repositories.dart';

/// 45-hour counter per employee: weekly normal hours + overtime bar and the
/// 270 h season-overtime ceiling (plan §12-4).
class HoursScreen extends ConsumerWidget {
  const HoursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (week) {
        if (week == null) return const Center(child: Text('Plan yok'));
        final hours = _weeklyHours(week);
        final ids = hours.keys.toList()..sort();
        return ListView.builder(
          itemCount: ids.length,
          itemBuilder: (context, i) {
            final id = ids[i];
            final h = hours[id]!;
            final over45 = h > 45;
            return ListTile(
              title: Text(id),
              subtitle: HoursBar(hours: h),
              trailing: Text('${h.toStringAsFixed(1)} sa',
                  style: TextStyle(
                    color: over45 ? Colors.red : null,
                    fontWeight: over45 ? FontWeight.bold : null,
                  )),
            );
          },
        );
      },
    );
  }

  Map<String, double> _weeklyHours(WeeklyPlan week) {
    final m = <String, double>{};
    for (final a in week.assignments) {
      m[a.employeeId] = (m[a.employeeId] ?? 0) + (a.working ? 7.5 : 0) + a.overtimeH;
    }
    return m;
  }
}

class HoursBar extends StatelessWidget {
  final double hours;
  const HoursBar({super.key, required this.hours});

  @override
  Widget build(BuildContext context) {
    final clamped = hours.clamp(0.0, 70.0) / 70.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(
          value: clamped,
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          color: hours > 45 ? Colors.red : Colors.green,
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('45 sa sözleşme', style: TextStyle(fontSize: 10)),
            Text('Sezonluk fazla mesai tavanı 270 sa', style: TextStyle(fontSize: 10)),
          ],
        ),
      ],
    );
  }
}
