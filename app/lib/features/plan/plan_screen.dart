import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design.dart';
import '../../core/mock_data.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

/// The weekly roster grid: employees × 7 days with color-coded shift cells,
/// overtime badges, weekly-hour totals and a legend.
class PlanScreen extends ConsumerWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(currentPlanProvider);
    final session = ref.watch(sessionProvider);
    return plan.maybeWhen(
      data: (week) => week == null
          ? const _OfflineHint()
          : _PlanBody(week: week, isManager: session?.isManager ?? false),
      orElse: () => const Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
    );
  }
}

class _PlanBody extends ConsumerWidget {
  final WeeklyPlan week;
  final bool isManager;
  const _PlanBody({required this.week, required this.isManager});

  static const _dayLabels = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  static const _dayIcons = [
    null, null, null, null, null,
    Icons.weekend, // weekend
    Icons.nightlight_round, // event night + post-night rest
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byEmp = week.byEmployee();
    final employees = ref.watch(employeesProvider).value ?? MockOrg.employees;
    final planned = employees.where((e) => e.id != 'e01').toList()
      ..sort((a, b) => a.id.compareTo(b.id));

    return Column(
      children: [
        _toolbar(context, ref),
        Divider(height: 1, color: Theme.of(context).dividerColor),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: SizedBox(
              width: 1080,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _headerRow(context),
                  const SizedBox(height: 8),
                  for (final e in planned)
                    _EmployeeRow(
                      employee: e,
                      assignments: _weekAssignments(byEmp[e.id] ?? [], week),
                    ),
                  const SizedBox(height: 14),
                  _legend(context),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<Assignment?> _weekAssignments(List<Assignment> list, WeeklyPlan week) {
    final cells = List<Assignment?>.filled(7, null);
    for (final a in list) {
      final d = a.date.difference(week.weekStart).inDays;
      if (d >= 0 && d < 7) cells[d] = a;
    }
    return cells;
  }

  Widget _toolbar(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          Icon(Icons.calendar_view_week_outlined, size: 18, color: V.teal),
          const SizedBox(width: 8),
          Text(
            '${_fmt(week.weekStart)} – ${_fmt(week.weekStart.add(const Duration(days: 6)))} · 2026 Zirve Sezon',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
          ),
          const Spacer(),
          const StatusPill('YAYIMLANMIŞ', color: V.teal, icon: Icons.public),
          const SizedBox(width: 8),
          if (isManager)
            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                textStyle: const TextStyle(fontSize: 12.5),
              ),
              onPressed: () => _generate(context, ref),
              icon: const Icon(Icons.auto_awesome, size: 15),
              label: const Text('Planı Oluştur (GA)'),
            ),
        ],
      ),
    );
  }

  Future<void> _generate(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await repo.generateWeek(week.weekStart);
      ref.invalidate(currentPlanProvider);
      messenger.showSnackBar(const SnackBar(
          content: Text('GA yeni planı çözdü — taslak olarak kaydedildi (demo veri).')));
    } on ServerUnavailableException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Sunucuya ulaşılamadı: ${e.message}')));
    }
  }

  Widget _headerRow(BuildContext context) {
    return Row(
      children: [
        const SizedBox(width: 214),
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 3),
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: i >= 5
                    ? V.amber.withValues(alpha: .08)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_dayIcons[i] != null) ...[
                    Icon(_dayIcons[i], size: 11, color: i == 6 ? V.violet : V.amber),
                    const SizedBox(width: 3),
                  ],
                  Text(_dayLabels[i],
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                ],
              ),
            ),
          ),
        const SizedBox(width: 52),
        const SizedBox(width: 60),
      ],
    );
  }

  Widget _legend(BuildContext context) {
    const items = [
      ('MORNING', 'Sabah 08:30-16:30'),
      ('EVENING', 'Akşam 13:30-21:30'),
      ('NIGHT', 'Gece etkinlik'),
      ('OFF', 'Haftalık izin'),
      ('LEAVE', 'Raporlu'),
    ];
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final (shift, label) in items)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: V.shiftColor(shift),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 6),
                Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_circle_outline, size: 11, color: V.amber),
              const SizedBox(width: 4),
              const Text('fazla mesai saati',
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500)),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmployeeRow extends StatelessWidget {
  final EmployeeInfo employee;
  final List<Assignment?> assignments;
  const _EmployeeRow({required this.employee, required this.assignments});

  @override
  Widget build(BuildContext context) {
    final hours = assignments.fold<double>(
        0, (acc, a) => acc + (a != null && a.working ? 7.5 + a.overtimeH : 0));
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.white.withValues(alpha: .015)
            : Colors.white.withValues(alpha: .5),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 214,
            child: Row(
              children: [
                const SizedBox(width: 6),
                InitialAvatar(employee.name, size: 28),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(employee.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                      Text(employee.role,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: .55))),
                    ],
                  ),
                ),
              ],
            ),
          ),
          for (final a in assignments)
            Expanded(
              child: _ShiftCell(assignment: a, compact: false),
            ),
          SizedBox(
            width: 52,
            child: Text(
              hours.toStringAsFixed(1),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: hours > 45 ? V.rose : null,
              ),
            ),
          ),
          SizedBox(
            width: 60,
            child: _hoursBar(hours),
          ),
        ],
      ),
    );
  }

  Widget _hoursBar(double hours) {
    final ratio = (hours / 52).clamp(0.0, 1.0);
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: hours == 0 ? 0 : ratio,
            minHeight: 4,
            backgroundColor: Colors.white.withValues(alpha: .08),
            color: hours > 45 ? V.rose : hours >= 42 ? V.amber : V.teal,
          ),
        ),
      ],
    );
  }
}

class _ShiftCell extends StatelessWidget {
  final Assignment? assignment;
  final bool compact;
  const _ShiftCell({required this.assignment, required this.compact});

  @override
  Widget build(BuildContext context) {
    if (assignment == null) {
      return const SizedBox(height: 42);
    }
    final a = assignment!;
    final color = V.shiftColor(a.shift);
    final working = a.working;
    return Container(
      height: 42,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        gradient: working
            ? LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [color.withValues(alpha: .30), color.withValues(alpha: .13)],
              )
            : null,
        color: working ? null : color.withValues(alpha: .10),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: color.withValues(alpha: working ? .55 : .3)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                V.shiftLabel(a.shift),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: color,
                ),
              ),
              if (a.overtimeH > 0) ...[
                const SizedBox(width: 3),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 1),
                  decoration: BoxDecoration(
                    color: V.amber.withValues(alpha: .22),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: V.amber.withValues(alpha: .5)),
                  ),
                  child: Text('+${a.overtimeH}',
                      style: const TextStyle(
                          fontSize: 8.5, fontWeight: FontWeight.w800, color: V.amber)),
                ),
              ],
            ],
          ),
          if (working && a.position != null && !compact)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                a.position!.replaceAll('_', ' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 8, fontWeight: FontWeight.w600, color: color.withValues(alpha: .9)),
              ),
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
          Icon(Icons.cloud_off_outlined, size: 48, color: Theme.of(context).disabledColor),
          const SizedBox(height: 8),
          Text('Sunucuya ulaşılamıyor', style: Theme.of(context).textTheme.titleMedium),
          const Text('Son yayımlanmış plan salt okunur önbellekte.'),
        ],
      ),
    );
  }
}

String _fmt(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
