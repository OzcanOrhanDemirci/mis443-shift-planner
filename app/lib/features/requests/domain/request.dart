/// Staff requests: the free-text message, what the LLM understood of it, the
/// rule check and proposed repair, and the decision.
library;

import '../../../core/util/lang.dart';
import '../../schedule/domain/plan.dart';

enum ReqIntent { absence, leaveRequest, swap, availability, overtimeOffer, late, other }

ReqIntent intentFrom(String? s) => switch (s) {
      'absence' => ReqIntent.absence,
      'leave_request' => ReqIntent.leaveRequest,
      'swap' => ReqIntent.swap,
      'availability' => ReqIntent.availability,
      'overtime_offer' => ReqIntent.overtimeOffer,
      'late' => ReqIntent.late,
      _ => ReqIntent.other,
    };

String intentCode(ReqIntent i) => switch (i) {
      ReqIntent.absence => 'absence',
      ReqIntent.leaveRequest => 'leave_request',
      ReqIntent.swap => 'swap',
      ReqIntent.availability => 'availability',
      ReqIntent.overtimeOffer => 'overtime_offer',
      ReqIntent.late => 'late',
      ReqIntent.other => 'other',
    };

class ParsedRequest {
  const ParsedRequest({
    required this.intent,
    this.employee,
    this.counterpart,
    this.dateExpressions = const [],
    this.resolvedDates = const [],
    this.shift,
    this.reason,
    this.urgency,
    this.confidence = 0,
    this.needsClarification = false,
    String? clarificationQuestion,
    String? clarificationQuestionEn,
  })  : _clarificationQuestion = clarificationQuestion,
        _clarificationQuestionEn = clarificationQuestionEn;

  final ReqIntent intent;
  final String? employee;
  final String? counterpart;
  final List<String> dateExpressions;
  final List<DateTime> resolvedDates;
  final String? shift; // MORNING | EVENING | NIGHT | ALL | null
  final String? reason; // sick | family | personal | other
  final String? urgency; // same_day | next_day | future
  final double confidence;
  final bool needsClarification;
  final String? _clarificationQuestion;
  final String? _clarificationQuestionEn;

  String? get clarificationQuestion =>
      AppLang.en ? _clarificationQuestionEn ?? _clarificationQuestion : _clarificationQuestion;

  factory ParsedRequest.fromJson(Map<String, dynamic> j) => ParsedRequest(
        intent: intentFrom(j['intent'] as String?),
        employee: j['employee'] as String?,
        counterpart: j['counterpart'] as String?,
        dateExpressions: [for (final s in (j['date_expressions'] as List? ?? const [])) '$s'],
        resolvedDates: [
          for (final s in (j['resolved_dates'] as List? ?? const []))
            if (DateTime.tryParse('$s') != null) DateTime.parse('$s'),
        ],
        shift: j['shift'] as String?,
        reason: j['reason'] as String?,
        urgency: j['urgency'] as String?,
        confidence: (j['confidence'] as num?)?.toDouble() ?? 0,
        needsClarification: j['needs_clarification'] as bool? ?? false,
        clarificationQuestion: j['clarification_question'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'intent': intentCode(intent),
        'employee': employee,
        'counterpart': counterpart,
        'date_expressions': dateExpressions,
        'resolved_dates': [for (final d in resolvedDates) isoDate(d)],
        'shift': shift,
        'reason': reason,
        'urgency': urgency,
        'confidence': confidence,
        'needs_clarification': needsClarification,
        'clarification_question': clarificationQuestion,
      };

  ParsedRequest copyWith({
    ReqIntent? intent,
    String? employee,
    String? counterpart,
    bool clearCounterpart = false,
    List<DateTime>? resolvedDates,
    String? shift,
    bool clearShift = false,
    String? reason,
    bool clearClarification = false,
  }) =>
      ParsedRequest(
        intent: intent ?? this.intent,
        employee: employee ?? this.employee,
        counterpart: clearCounterpart ? null : (counterpart ?? this.counterpart),
        dateExpressions: dateExpressions,
        resolvedDates: resolvedDates ?? this.resolvedDates,
        shift: clearShift ? null : (shift ?? this.shift),
        reason: reason ?? this.reason,
        urgency: urgency,
        confidence: confidence,
        needsClarification: !clearClarification && needsClarification,
        clarificationQuestion: clearClarification ? null : _clarificationQuestion,
        clarificationQuestionEn: clearClarification ? null : _clarificationQuestionEn,
      );
}

/// One changed cell of a proposed repair.
class DiffRow {
  const DiffRow(this.employee, this.day, this.from, this.to);
  final String employee;
  final int day;
  final String from; // engine form: OFF, LEAVE, MORNING/KITCHEN+1h
  final String to;

  factory DiffRow.fromJson(Map<String, dynamic> j) => DiffRow(
      j['employee'] as String? ?? '', (j['day'] as num?)?.toInt() ?? 0, '${j['from']}', '${j['to']}');

  Map<String, dynamic> toJson() => {'employee': employee, 'day': day, 'from': from, 'to': to};
}

/// The rule check and proposed repair stored with a request.
class RequestCheck {
  const RequestCheck({
    required this.accepted,
    required this.diff,
    required this.violations,
    this.plan,
    this.baseScheduleId,
  });

  final bool accepted;
  final List<DiffRow> diff;
  final List<Violation> violations;
  final WeekPlan? plan;
  final String? baseScheduleId;

  factory RequestCheck.fromJson(Map<String, dynamic> j) => RequestCheck(
        accepted: j['accepted'] as bool? ?? false,
        diff: [for (final d in (j['diff'] as List? ?? const [])) DiffRow.fromJson((d as Map).cast())],
        violations: [
          for (final v in (j['violations'] as List? ?? const [])) Violation.fromJson((v as Map).cast()),
        ],
        plan: j['plan'] == null ? null : WeekPlan.fromJson((j['plan'] as Map).cast()),
        baseScheduleId: j['base_schedule'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'accepted': accepted,
        'diff': [for (final d in diff) d.toJson()],
        'violations': [for (final v in violations) v.toJson()],
        if (plan != null) 'plan': plan!.toJson(),
        if (baseScheduleId != null) 'base_schedule': baseScheduleId,
      };
}

enum RequestStatus { pending, counterpartAccepted, counterpartDeclined, approved, rejected, needsClarification }

RequestStatus statusFrom(String? s) => switch (s) {
      'counterpart_accepted' => RequestStatus.counterpartAccepted,
      'counterpart_declined' => RequestStatus.counterpartDeclined,
      'approved' => RequestStatus.approved,
      'rejected' => RequestStatus.rejected,
      'needs_clarification' => RequestStatus.needsClarification,
      _ => RequestStatus.pending,
    };

String statusCode(RequestStatus s) => switch (s) {
      RequestStatus.pending => 'pending',
      RequestStatus.counterpartAccepted => 'counterpart_accepted',
      RequestStatus.counterpartDeclined => 'counterpart_declined',
      RequestStatus.approved => 'approved',
      RequestStatus.rejected => 'rejected',
      RequestStatus.needsClarification => 'needs_clarification',
    };

enum RequestSource { app, share, manager }

class ShiftRequest {
  const ShiftRequest({
    required this.id,
    required this.employeeId,
    this.counterpartId,
    required this.rawText,
    this.source = RequestSource.app,
    this.parsed,
    this.status = RequestStatus.pending,
    this.check,
    String? explanation,
    String? explanationEn,
    this.decidedBy,
    this.decidedAt,
    required this.created,
  })  : _explanation = explanation,
        _explanationEn = explanationEn;

  final String id;

  /// Engine ids (e16) of the requester and the swap counterpart.
  final String employeeId;
  final String? counterpartId;
  final String rawText;
  final RequestSource source;
  final ParsedRequest? parsed;
  final RequestStatus status;
  final RequestCheck? check;
  final String? _explanation;
  final String? _explanationEn;
  String? get explanation => AppLang.en ? _explanationEn ?? _explanation : _explanation;
  final String? decidedBy;
  final DateTime? decidedAt;
  final DateTime created;

  bool get isSwap => parsed?.intent == ReqIntent.swap;
  bool get needsClarification => parsed?.needsClarification == true;

  /// Still waiting for someone. A swap the counterpart declined is closed:
  /// nobody can approve it any more.
  bool get open =>
      status == RequestStatus.pending ||
      status == RequestStatus.counterpartAccepted ||
      status == RequestStatus.needsClarification;

  /// A swap waits for the counterpart before the manager can approve.
  bool get awaitingCounterpart => isSwap && !needsClarification && status == RequestStatus.pending;

  ShiftRequest copyWith({
    String? id,
    String? employeeId,
    String? counterpartId,
    bool clearCounterpart = false,
    ParsedRequest? parsed,
    RequestStatus? status,
    RequestCheck? check,
    bool clearCheck = false,
    String? explanation,
    String? explanationEn,
    String? decidedBy,
    DateTime? decidedAt,
  }) =>
      ShiftRequest(
        id: id ?? this.id,
        employeeId: employeeId ?? this.employeeId,
        counterpartId: clearCounterpart ? null : (counterpartId ?? this.counterpartId),
        rawText: rawText,
        source: source,
        parsed: parsed ?? this.parsed,
        status: status ?? this.status,
        check: clearCheck ? null : (check ?? this.check),
        explanation: explanation ?? _explanation,
        explanationEn: explanation == null ? _explanationEn : explanationEn,
        decidedBy: decidedBy ?? this.decidedBy,
        decidedAt: decidedAt ?? this.decidedAt,
        created: created,
      );
}
