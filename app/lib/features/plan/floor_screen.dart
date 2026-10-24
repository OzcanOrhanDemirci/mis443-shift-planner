import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

const _floorNames = {'LOW': 'Alt kat · deniz', 'MID': 'Orta kat · restoran & bar', 'UP': 'Üst kat · giriş & depo'};
const _positionFloor = {
  'KITCHEN': 'MID', 'DISH': 'MID', 'BAR': 'MID', 'RESTAURANT': 'MID',
  'FLOOR_MID': 'MID', 'CASH': 'MID', // evening register
  'FLOOR_LOW': 'LOW', 'RUNNER': 'LOW',
  'RECEPTION': 'UP', 'SECURITY': 'UP', 'GROUNDS': 'UP', 'OFFICE': 'UP',
};

/// Three stacked floors, "who is where" at the slider hour (plan §12-3).
/// Missing positions show red; owner-at-register is highlighted.
class FloorScreen extends ConsumerWidget {
  const FloorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    return plan.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (week) => week == null
          ? const Center(child: Text('Plan yok'))
          : const _FloorView(),
    );
  }
}

class _FloorView extends StatefulWidget {
  const _FloorView();

  @override
  State<_FloorView> createState() => _FloorViewState();
}

class _FloorViewState extends State<_FloorView> {
  double _hour = 15.0; // PEAK by default

  @override
  Widget build(BuildContext context) {
    return Consumer(builder: (context, ref, _) {
      final week = ref.watch(currentPlanProvider).value;
      if (week == null) return const SizedBox();
      final day = _currentPlanDay(week);
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                Text('Saat: ${_hour.toStringAsFixed(0)}:00',
                    style: Theme.of(context).textTheme.titleMedium),
                Expanded(
                  child: Slider(
                    value: _hour,
                    min: 9,
                    max: 21,
                    divisions: 12,
                    label: '${_hour.toStringAsFixed(0)}:00',
                    onChanged: (v) => setState(() => _hour = v),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final floor in const ['LOW', 'MID', 'UP'])
                  _FloorCard(
                    floor: floor,
                    color: AppColors.floors[floor]!,
                    title: _floorNames[floor]!,
                    people: _peopleOn(week, day, floor),
                  ),
              ],
            ),
          ),
        ],
      );
    });
  }

  DateTime _currentPlanDay(WeeklyPlan week) {
    final now = DateTime.now();
    final day = now.isAfter(week.weekStart) &&
            now.isBefore(week.weekStart.add(const Duration(days: 7)))
        ? now
        : week.weekStart;
    return day;
  }

  List<({String name, String position, bool isOwner})> _peopleOn(
      WeeklyPlan week, DateTime day, String floor) {
    final out = <({String name, String position, bool isOwner})>[];
    for (final a in week.assignments) {
      if (!_sameDay(a.date, day)) continue;
      final f = _positionFloor[a.position];
      if (f != floor) continue;
      if (!_coversHour(a.shift, _hour)) continue;
      out.add((name: a.employeeId, position: a.position ?? '', isOwner: false));
    }
    return out;
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _coversHour(String shift, double hour) {
    switch (shift) {
      case 'MORNING':
        return hour >= 8.5 && hour < 16.5;
      case 'EVENING':
        return hour >= 13.5 && hour < 21.5;
      case 'NIGHT':
        return hour >= 21.5 || hour < 5;
      default:
        return false;
    }
  }
}

class _FloorCard extends StatelessWidget {
  final String floor;
  final Color color;
  final String title;
  final List<({String name, String position, bool isOwner})> people;

  const _FloorCard({
    required this.floor,
    required this.color,
    required this.title,
    required this.people,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.layers, color: color, size: 18),
              const SizedBox(width: 6),
              Text(title, style: Theme.of(context).textTheme.titleSmall),
            ]),
            const SizedBox(height: 8),
            if (people.isEmpty)
              const Text('Kimse yok', style: TextStyle(color: Colors.red))
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in people)
                    Chip(
                      avatar: CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.3),
                          child: Text(p.name.substring(0, 1))),
                      label: Text('${p.name} · ${p.position}'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
