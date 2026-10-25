import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

/// Three stacked floors as a stylized cross-section: who is where at the
/// slider hour, with PEAK highlighting and occupancy meters.
class FloorScreen extends ConsumerStatefulWidget {
  const FloorScreen({super.key});

  @override
  ConsumerState<FloorScreen> createState() => _FloorScreenState();
}

class _FloorScreenState extends ConsumerState<FloorScreen> {
  double _hour = 15.0;

  static const _floors = [
    (
      name: 'ÜST KAT',
      subtitle: 'Giriş · Karşılama · Depo',
      floor: 'UP',
      icon: Icons.meeting_room_outlined,
    ),
    (
      name: 'ORTA KAT',
      subtitle: 'Restoran · Bar · Mutfak · Kasa',
      floor: 'MID',
      icon: Icons.restaurant_outlined,
    ),
    (
      name: 'ALT KAT',
      subtitle: 'Şezlonglar · Deniz',
      floor: 'LOW',
      icon: Icons.beach_access_outlined,
    ),
  ];
  static const _positionFloor = {
    'KITCHEN': 'MID', 'DISH': 'MID', 'BAR': 'MID', 'RESTAURANT': 'MID',
    'FLOOR_MID': 'MID', 'CASH': 'MID', 'FLOOR_LOW': 'LOW', 'RUNNER': 'LOW',
    'RECEPTION': 'UP', 'SECURITY': 'UP', 'GROUNDS': 'UP', 'OFFICE': 'UP',
  };

  bool _covers(String shift, double h) => switch (shift) {
        'MORNING' => h >= 8.5 && h < 16.5,
        'EVENING' => h >= 13.5 && h < 21.5,
        'NIGHT' => h >= 21.5 || h < 5,
        _ => false,
      };

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(currentPlanProvider);
    return plan.maybeWhen(
      data: (week) => week == null
          ? const Center(child: Text('Plan yok'))
          : _body(context, week),
      orElse: () => const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
    );
  }

  Widget _body(BuildContext context, WeeklyPlan week) {
    final now = DateTime.now();
    final day = now.isAfter(week.weekStart) &&
            now.isBefore(week.weekStart.add(const Duration(days: 7)))
        ? now
        : week.weekStart.add(const Duration(days: 5)); // default: Saturday
    final isPeak = _hour >= 13.5 && _hour < 16.5;

    return Column(
      children: [
        // ---- time control -------------------------------------------------
        GlassCard(
          margin: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 74,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: V.brandGradient,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${_hour.toInt().toString().padLeft(2, '0')}:00',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 15, color: Color(0xFF06251F)),
                ),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 4,
                    activeTrackColor: V.teal,
                    inactiveTrackColor: V.teal.withValues(alpha: .15),
                    thumbColor: Colors.white,
                    overlayColor: V.teal.withValues(alpha: .15),
                    secondaryActiveTrackColor: V.amber,
                  ),
                  child: Slider(
                    value: _hour,
                    min: 9,
                    max: 21,
                    divisions: 12,
                    label: '${_hour.toInt()}:00',
                    onChanged: (v) => setState(() => _hour = v),
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: isPeak
                    ? const StatusPill('ZİRVE SAAT 13:30-16:30', color: V.amber, icon: Icons.local_fire_department_outlined)
                    : const StatusPill('NORMAL', color: V.sky, icon: Icons.waves_outlined),
              ),
            ],
          ),
        ),
        // ---- floors -------------------------------------------------------
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              for (var i = 0; i < _floors.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: i < 2 ? 14 : 0),
                  child: _FloorCard(
                    floor: _floors[i],
                    people: _peopleAt(week, day, _floors[i].floor),
                    isPeak: isPeak,
                  ),
                ),
              const SizedBox(height: 6),
              GlassCard(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, size: 14, color: V.sky),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Kaydırıcı saati değiştirin: katlarda o anda kimin, hangi pozisyonda '
                        'olduğu güncellenir. Eksik pozisyon kırmızı uyarıyla belirtilir.',
                        style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<({String id, String name, String position, bool morningRegister})> _peopleAt(
      WeeklyPlan week, DateTime day, String floor) {
    final out = <({String id, String name, String position, bool morningRegister})>[];
    for (final a in week.assignments) {
      if (!_sameDay(a.date, day)) continue;
      if (!a.working || !_covers(a.shift, _hour)) continue;
      // morning register sits on the LOW floor until 16:30
      var f = _positionFloor[a.position] ?? 'MID';
      var morningRegister = false;
      if (a.position == 'CASH') {
        final low = _hour < 16.5;
        f = low ? 'LOW' : 'MID';
        morningRegister = low;
      }
      if (f != floor) continue;
      out.add((
        id: a.employeeId,
        name: a.employeeId,
        position: a.position ?? '',
        morningRegister: morningRegister,
      ));
    }
    out.sort((x, y) => x.position.compareTo(y.position));
    return out;
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _FloorCard extends ConsumerWidget {
  final ({String name, String subtitle, String floor, IconData icon}) floor;
  final List<({String id, String name, String position, bool morningRegister})> people;
  final bool isPeak;

  const _FloorCard({required this.floor, required this.people, required this.isPeak});

  static const _floorAccent = {'UP': V.sky, 'MID': V.teal, 'LOW': V.amber};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accent = _floorAccent[floor.floor]!;
    final employees = ref.watch(employeesProvider).value ?? [];
    String nameOf(String id) => employees
        .firstWhere((e) => e.id == id,
            orElse: () => EmployeeInfo(
                id: id, name: id, role: '', positions: const [], experience: 1))
        .name;

    final byPosition = <String, List<String>>{};
    for (final p in people) {
      byPosition.putIfAbsent(p.position, () => []).add(nameOf(p.id));
    }
    final expected = floor.floor == 'MID'
        ? const ['KITCHEN', 'BAR', 'CASH', 'RESTAURANT', 'FLOOR_MID']
        : floor.floor == 'LOW'
            ? const ['FLOOR_LOW', 'RUNNER', 'CASH']
            : const ['RECEPTION', 'SECURITY', 'OFFICE'];

    return GlassCard(
      glow: isPeak ? accent : null,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // header band with perspective hint
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [accent.withValues(alpha: .16), accent.withValues(alpha: .03)],
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
              border: Border(bottom: BorderSide(color: accent.withValues(alpha: .25))),
            ),
            child: Row(
              children: [
                Icon(floor.icon, size: 17, color: accent),
                const SizedBox(width: 8),
                Text(floor.name,
                    style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.6, fontSize: 12.5)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(floor.subtitle,
                      style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .55))),
                ),
                StatusPill('${people.length} kişi', color: accent, icon: Icons.groups_outlined),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final pos in expected)
                  if (byPosition.containsKey(pos))
                    for (final name in byPosition[pos]!)
                      _PersonChip(
                        name: name,
                        position: pos,
                        accent: accent,
                        morningRegister:
                            pos == 'CASH' && floor.floor == 'LOW',
                      ),
                for (final pos in expected)
                  if (!byPosition.containsKey(pos))
                    _MissingChip(position: pos),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PersonChip extends StatelessWidget {
  final String name;
  final String position;
  final Color accent;
  final bool morningRegister;

  const _PersonChip({
    required this.name,
    required this.position,
    required this.accent,
    this.morningRegister = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: .05)
            : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: .4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InitialAvatar(name, size: 26),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              Text(
                morningRegister ? 'Kasa (alt)' : position.replaceAll('_', ' '),
                style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .55)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MissingChip extends StatelessWidget {
  final String position;
  const _MissingChip({required this.position});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: V.rose.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: V.rose.withValues(alpha: .45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, size: 13, color: V.rose),
          const SizedBox(width: 6),
          Text(
            '${position.replaceAll('_', ' ')} boş',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: V.rose),
          ),
        ],
      ),
    );
  }
}
