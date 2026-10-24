/// Domain models mirrored from the engine's JSON schemas (docs/api.md).
library;

class Assignment {
  final String employeeId;
  final DateTime date;
  final String shift; // MORNING | EVENING | NIGHT | OFF | LEAVE
  final String? position;
  final int overtimeH;

  Assignment({
    required this.employeeId,
    required this.date,
    required this.shift,
    this.position,
    this.overtimeH = 0,
  });

  factory Assignment.fromJson(Map<String, dynamic> j) => Assignment(
        employeeId: j['employee_id'] as String,
        date: DateTime.parse(j['date'] as String),
        shift: j['shift'] as String,
        position: j['position'] as String?,
        overtimeH: (j['overtime_h'] as num?)?.toInt() ?? 0,
      );

  bool get working => shift == 'MORNING' || shift == 'EVENING' || shift == 'NIGHT';
}

class WeeklyPlan {
  final DateTime weekStart;
  final List<Assignment> assignments;
  final String status; // draft | published
  final Map<String, dynamic>? evaluation;

  WeeklyPlan({
    required this.weekStart,
    required this.assignments,
    this.status = 'draft',
    this.evaluation,
  });

  factory WeeklyPlan.fromJson(Map<String, dynamic> j) => WeeklyPlan(
        weekStart: DateTime.parse(j['week_start'] as String),
        assignments: ((j['assignments'] as List?) ?? const [])
            .map((a) => Assignment.fromJson(a as Map<String, dynamic>))
            .toList(),
        status: (j['status'] as String?) ?? 'draft',
        evaluation: j['evaluation'] as Map<String, dynamic>?,
      );

  /// 7x employee grid: assignments grouped per employee.
  Map<String, List<Assignment>> byEmployee() {
    final m = <String, List<Assignment>>{};
    for (final a in assignments) {
      m.putIfAbsent(a.employeeId, () => []).add(a);
    }
    for (final list in m.values) {
      list.sort((a, b) => a.date.compareTo(b.date));
    }
    return m;
  }
}

class EmployeeInfo {
  final String id;
  final String name;
  final String role;
  final List<String> positions;
  final int experience;

  EmployeeInfo({
    required this.id,
    required this.name,
    required this.role,
    required this.positions,
    required this.experience,
  });

  factory EmployeeInfo.fromJson(Map<String, dynamic> j) => EmployeeInfo(
        id: j['id'] as String,
        name: (j['display_name'] ?? j['name'] ?? '') as String,
        role: j['role'] as String? ?? '',
        positions: ((j['positions'] as List?) ?? [])
            .map((e) => e.toString())
            .toList(),
        experience: (j['experience'] as num?)?.toInt() ?? 1,
      );
}

class ViolationInfo {
  final String rule;
  final String category;
  final String? employeeName;
  final int? day;
  final String messageTr;

  ViolationInfo({
    required this.rule,
    required this.category,
    this.employeeName,
    this.day,
    required this.messageTr,
  });

  factory ViolationInfo.fromJson(Map<String, dynamic> j) => ViolationInfo(
        rule: j['rule'] as String,
        category: j['category'] as String? ?? 'business',
        employeeName: j['employee_name'] as String?,
        day: (j['day'] as num?)?.toInt(),
        messageTr: (j['message_tr'] ?? j['message_en'] ?? '') as String,
      );
}

class ParsedRequestInfo {
  final String intent;
  final String? employee;
  final String? counterpart;
  final List<String> resolvedDates;
  final String? shift;
  final bool needsClarification;
  final String? clarificationQuestion;

  ParsedRequestInfo({
    required this.intent,
    this.employee,
    this.counterpart,
    required this.resolvedDates,
    this.shift,
    required this.needsClarification,
    this.clarificationQuestion,
  });

  factory ParsedRequestInfo.fromJson(Map<String, dynamic> j) =>
      ParsedRequestInfo(
        intent: j['intent'] as String? ?? 'other',
        employee: j['employee'] as String?,
        counterpart: j['counterpart'] as String?,
        resolvedDates: ((j['resolved_dates'] as List?) ?? [])
            .map((e) => e.toString())
            .toList(),
        shift: j['shift'] as String?,
        needsClarification: j['needs_clarification'] as bool? ?? false,
        clarificationQuestion: j['clarification_question'] as String?,
      );
}
