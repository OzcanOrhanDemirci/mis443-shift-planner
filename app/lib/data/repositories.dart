import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/config.dart';
import 'models.dart';

/// Thrown when the engine or PocketBase is unreachable — the UI shows the
/// offline hint (cached read-only plan) instead of a crash.
class ServerUnavailableException implements Exception {
  final String message;
  ServerUnavailableException(this.message);
  @override
  String toString() => message;
}

/// Thin engine API client (docs/api.md). The bearer token comes from the
/// PocketBase session.
class EngineClient {
  final http.Client _http;
  final String token;

  EngineClient({http.Client? client, this.token = ''})
      : _http = client ?? http.Client();

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    try {
      final resp = await _http.post(
        Uri.parse('${AppConfig.engineUrl}$path'),
        headers: _headers,
        body: jsonEncode(body),
      );
      final data = jsonDecode(resp.body);
      if (resp.statusCode >= 400) {
        throw ServerUnavailableException(
            (data as Map)['detail']?.toString() ?? 'HTTP ${resp.statusCode}');
      }
      return data as Map<String, dynamic>;
    } on http.ClientException {
      throw ServerUnavailableException('engine unreachable');
    }
  }

  Future<WeeklyPlan> solve({
    required DateTime weekStart,
    String method = 'ga',
    int seed = 0,
  }) async {
    final data = await _post('/solve', {
      'week': {
        'week_start': weekStart.toIso8601String().substring(0, 10),
      },
      'method': method,
      'seed': seed,
    });
    return WeeklyPlan.fromJson(data['plan'] as Map<String, dynamic>);
  }

  Future<(List<ViolationInfo>, WeeklyPlan)> validate(WeeklyPlan plan) async {
    final data = await _post('/validate', {
      'week_start': plan.weekStart.toIso8601String().substring(0, 10),
      'assignments': plan.assignments
          .map((a) => {
                'employee_id': a.employeeId,
                'date': a.date.toIso8601String().substring(0, 10),
                'shift': a.shift,
                'position': a.position,
                'overtime_h': a.overtimeH,
              })
          .toList(),
    });
    final violations = ((data['violations'] as List?) ?? [])
        .map((v) => ViolationInfo.fromJson(v as Map<String, dynamic>))
        .toList();
    return (violations, plan);
  }

  Future<ParsedRequestInfo> parseRequest(String message, String sender) async {
    final data = await _post('/parse-request', {
      'message': message,
      'sender': sender,
      'sent_at': DateTime.now().toIso8601String(),
    });
    return ParsedRequestInfo.fromJson(data);
  }

  Future<String> explain(Map<String, dynamic> facts) async {
    final data = await _post('/explain', {'facts': facts});
    return data['text'] as String? ?? '';
  }

  Future<Map<String, dynamic>> agent(String question, WeeklyPlan plan) async {
    return _post('/agent', {
      'question': question,
      'plan': {
        'week_start': plan.weekStart.toIso8601String().substring(0, 10),
        'assignments': plan.assignments
            .map((a) => {
                  'employee_id': a.employeeId,
                  'date': a.date.toIso8601String().substring(0, 10),
                  'shift': a.shift,
                  'position': a.position,
                  'overtime_h': a.overtimeH,
                })
            .toList(),
      },
      'week': {'week_start': plan.weekStart.toIso8601String().substring(0, 10)},
    });
  }
}

/// Repository abstraction so tests run against fakes (plan §15).
abstract class PlanRepository {
  Future<List<EmployeeInfo>> employees();
  Future<WeeklyPlan?> currentWeek();
  Future<WeeklyPlan> generateWeek(DateTime weekStart);
  Future<List<ViolationInfo>> validate(WeeklyPlan plan);
}

class RemotePlanRepository implements PlanRepository {
  final EngineClient engine;
  RemotePlanRepository(this.engine);

  @override
  Future<List<EmployeeInfo>> employees() async => [];

  @override
  Future<WeeklyPlan?> currentWeek() async => null;

  @override
  Future<WeeklyPlan> generateWeek(DateTime weekStart) =>
      engine.solve(weekStart: weekStart);

  @override
  Future<List<ViolationInfo>> validate(WeeklyPlan plan) async {
    final (violations, _) = await engine.validate(plan);
    return violations;
  }
}

/// Fake used by widget tests: the §4.4 roster with a tiny fixed plan.
class FakePlanRepository implements PlanRepository {
  bool failNext = false;

  final employeesList = [
    EmployeeInfo(id: 'e09', name: 'Elif', role: 'CASHIER', positions: ['CASH'], experience: 3),
    EmployeeInfo(id: 'e16', name: 'Ali', role: 'POOL', positions: ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], experience: 3),
    EmployeeInfo(id: 'e12', name: 'Emre', role: 'RESTAURANT_WAITER', positions: ['RESTAURANT'], experience: 3),
  ];

  WeeklyPlan _week(DateTime start) {
    final a = <Assignment>[];
    for (var d = 0; d < 7; d++) {
      for (final e in employeesList) {
        final off = (e.id == 'e16' && d == 2) || (e.id == 'e09' && d == 4);
        a.add(Assignment(
          employeeId: e.id,
          date: start.add(Duration(days: d)),
          shift: off ? 'OFF' : (d % 2 == 0 ? 'MORNING' : 'EVENING'),
          position: off ? null : e.positions.first,
        ));
      }
    }
    return WeeklyPlan(weekStart: start, assignments: a, status: 'published');
  }

  @override
  Future<List<EmployeeInfo>> employees() async => employeesList;

  @override
  Future<WeeklyPlan?> currentWeek() async {
    if (failNext) throw ServerUnavailableException('offline');
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return _week(monday);
  }

  @override
  Future<WeeklyPlan> generateWeek(DateTime weekStart) async => _week(weekStart);

  @override
  Future<List<ViolationInfo>> validate(WeeklyPlan plan) async => [];
}

/// Session state: PocketBase token + role.
class Session {
  final String token;
  final String role;
  final String? business;
  Session(this.token, this.role, this.business);
  bool get isManager => role == 'manager';
}

/// Providers (manual Riverpod 3 — no codegen; see docs/decisions.md).
class SessionNotifier extends Notifier<Session?> {
  @override
  Session? build() => null;
  void set(Session? s) => state = s;
}

final sessionProvider = NotifierProvider<SessionNotifier, Session?>(SessionNotifier.new);

final repositoryProvider = Provider<PlanRepository>((ref) {
  final session = ref.watch(sessionProvider);
  if (session == null) return FakePlanRepository();
  return RemotePlanRepository(
      EngineClient(token: session.token));
});

/// Current published plan (offline: last cached, read-only).
final currentPlanProvider = FutureProvider<WeeklyPlan?>((ref) async {
  final repo = ref.watch(repositoryProvider);
  try {
    return await repo.currentWeek();
  } on ServerUnavailableException {
    return null; // UI shows the offline hint
  }
});
