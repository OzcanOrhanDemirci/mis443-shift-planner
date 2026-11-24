/// Weekly plan documents as the engine exchanges them (docs/api.md, Ek B),
/// plus the schedule record that stores a plan version.
library;

import '../../../core/util/lang.dart';

enum Shift {
  morning('MORNING'),
  evening('EVENING'),
  night('NIGHT'),
  off('OFF'),
  leave('LEAVE');

  const Shift(this.code);
  final String code;

  bool get works => this == morning || this == evening || this == night;

  static Shift parse(String? c) => switch (c) {
        'MORNING' => morning,
        'EVENING' => evening,
        'NIGHT' => night,
        'LEAVE' => leave,
        _ => off,
      };
}

class Assignment {
  const Assignment({
    required this.employeeId,
    required this.date,
    required this.shift,
    this.position,
    this.overtimeH = 0,
  });

  final String employeeId;
  final DateTime date;
  final Shift shift;
  final String? position;
  final int overtimeH;

  double get hours => shift.works ? 7.5 + overtimeH : 0;

  factory Assignment.fromJson(Map<String, dynamic> j) => Assignment(
        employeeId: j['employee_id'] as String,
        date: DateTime.parse(j['date'] as String),
        shift: Shift.parse(j['shift'] as String?),
        position: j['position'] as String?,
        overtimeH: (j['overtime_h'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'employee_id': employeeId,
        'date': isoDate(date),
        'shift': shift.code,
        'position': shift.works ? position : null,
        'overtime_h': shift.works && shift != Shift.night ? overtimeH : 0,
      };

  Assignment copyWith({Shift? shift, String? position, int? overtimeH, bool clearPosition = false}) =>
      Assignment(
        employeeId: employeeId,
        date: date,
        shift: shift ?? this.shift,
        position: clearPosition ? null : (position ?? this.position),
        overtimeH: overtimeH ?? this.overtimeH,
      );

  bool sameAs(Assignment o) =>
      shift == o.shift && position == o.position && overtimeH == o.overtimeH;
}

String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime mondayOf(DateTime d) => dateOnly(d).subtract(Duration(days: d.weekday - 1));

class WeekPlan {
  WeekPlan(this.weekStart, this.cells);

  final DateTime weekStart;

  /// employee id -> 7 assignments (Monday..Sunday).
  final Map<String, List<Assignment>> cells;

  factory WeekPlan.fromJson(Map<String, dynamic> j) {
    final ws = DateTime.parse(j['week_start'] as String);
    final cells = <String, List<Assignment?>>{};
    for (final a in (j['assignments'] as List)) {
      final as = Assignment.fromJson((a as Map).cast<String, dynamic>());
      final d = dateOnly(as.date).difference(ws).inDays;
      if (d < 0 || d > 6) continue;
      (cells[as.employeeId] ??= List<Assignment?>.filled(7, null))[d] = as;
    }
    return WeekPlan(ws, {
      for (final e in cells.entries)
        e.key: [
          for (var d = 0; d < 7; d++)
            e.value[d] ??
                Assignment(employeeId: e.key, date: ws.add(Duration(days: d)), shift: Shift.off),
        ],
    });
  }

  Map<String, dynamic> toJson() => {
        'week_start': isoDate(weekStart),
        'assignments': [
          for (final row in cells.values)
            for (final a in row) a.toJson(),
        ],
      };

  Assignment? at(String employeeId, int day) => cells[employeeId]?[day];

  DateTime day(int i) => weekStart.add(Duration(days: i));

  WeekPlan replace(String employeeId, int day, Assignment a) {
    final next = {for (final e in cells.entries) e.key: List<Assignment>.of(e.value)};
    next[employeeId]![day] = a;
    return WeekPlan(weekStart, next);
  }

  double weeklyHours(String employeeId) =>
      (cells[employeeId] ?? const []).fold(0.0, (s, a) => s + a.hours);

  int weeklyOvertime(String employeeId) =>
      (cells[employeeId] ?? const []).fold(0, (s, a) => s + a.overtimeH);

  /// Cells that differ from [other], as (employee id, day).
  List<(String, int)> diff(WeekPlan other) {
    final out = <(String, int)>[];
    for (final e in cells.entries) {
      for (var d = 0; d < 7; d++) {
        final o = other.at(e.key, d);
        if (o == null || !e.value[d].sameAs(o)) out.add((e.key, d));
      }
    }
    return out;
  }
}

class Violation {
  const Violation({
    required this.rule,
    required this.category,
    this.employeeId,
    this.employeeName,
    this.day,
    required this.messageTr,
    required this.messageEn,
  });

  final String rule;
  final String category;
  final String? employeeId;
  final String? employeeName;
  final int? day;
  final String messageTr;
  final String messageEn;

  bool get legal => category == 'legal';

  /// The message in the language on screen.
  String get message => AppLang.en && messageEn.isNotEmpty ? messageEn : messageTr;

  factory Violation.fromJson(Map<String, dynamic> j) => Violation(
        rule: j['rule'] as String? ?? '?',
        category: j['category'] as String? ?? 'business',
        employeeId: j['employee_id'] as String?,
        employeeName: j['employee_name'] as String?,
        day: (j['day'] as num?)?.toInt(),
        messageTr: j['message_tr'] as String? ?? '',
        messageEn: j['message_en'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {
        'rule': rule,
        'category': category,
        'employee_id': employeeId,
        'employee_name': employeeName,
        'day': day,
        'message_tr': messageTr,
        'message_en': messageEn,
      };
}

class Evaluation {
  const Evaluation({required this.objectiveTry, required this.breakdown, required this.metrics});

  final double objectiveTry;
  final Map<String, double> breakdown;
  final Map<String, double> metrics;

  double m(String k) => metrics[k] ?? 0;

  factory Evaluation.fromJson(Map<String, dynamic> j) => Evaluation(
        objectiveTry: (j['objective_try'] as num?)?.toDouble() ?? 0,
        breakdown: _nums(j['breakdown']),
        metrics: _nums(j['metrics']),
      );

  Map<String, dynamic> toJson() =>
      {'objective_try': objectiveTry, 'breakdown': breakdown, 'metrics': metrics};

  static Map<String, double> _nums(Object? o) => {
        for (final e in ((o as Map?) ?? const {}).entries)
          if (e.value is num) e.key as String: (e.value as num).toDouble(),
      };
}

enum ScheduleStatus { draft, published }

class Schedule {
  const Schedule({
    required this.id,
    required this.weekStart,
    required this.status,
    required this.version,
    required this.plan,
    this.evaluation,
    this.violations = const [],
    this.solverInfo = const {},
    this.createdBy,
    this.updated,
  });

  final String id;
  final DateTime weekStart;
  final ScheduleStatus status;
  final int version;
  final WeekPlan plan;
  final Evaluation? evaluation;
  final List<Violation> violations;
  final Map<String, dynamic> solverInfo;
  final String? createdBy;
  final DateTime? updated;

  bool get published => status == ScheduleStatus.published;

  Schedule copyWith({
    String? id,
    ScheduleStatus? status,
    int? version,
    WeekPlan? plan,
    Evaluation? evaluation,
    List<Violation>? violations,
    Map<String, dynamic>? solverInfo,
    DateTime? updated,
  }) =>
      Schedule(
        id: id ?? this.id,
        weekStart: weekStart,
        status: status ?? this.status,
        version: version ?? this.version,
        plan: plan ?? this.plan,
        evaluation: evaluation ?? this.evaluation,
        violations: violations ?? this.violations,
        solverInfo: solverInfo ?? this.solverInfo,
        createdBy: createdBy,
        updated: updated ?? this.updated,
      );
}

/// What /solve returns.
class SolveResult {
  const SolveResult(this.plan, this.evaluation, this.violations, this.solverInfo);
  final WeekPlan plan;
  final Evaluation evaluation;
  final List<Violation> violations;
  final Map<String, dynamic> solverInfo;

  factory SolveResult.fromJson(Map<String, dynamic> j) => SolveResult(
        WeekPlan.fromJson((j['plan'] as Map).cast<String, dynamic>()),
        Evaluation.fromJson((j['evaluation'] as Map).cast<String, dynamic>()),
        [for (final v in (j['violations'] as List? ?? const [])) Violation.fromJson((v as Map).cast())],
        ((j['solver_info'] as Map?) ?? const {}).cast<String, dynamic>(),
      );
}
