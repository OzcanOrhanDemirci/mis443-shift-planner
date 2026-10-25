import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../core/config.dart';
import 'models.dart';
import '../core/mock_data.dart';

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

/// Demo/fake repository: the full §4.4 roster with a rich deterministic
/// plan (core/mock_data.dart) — powers demo mode and widget tests.
class FakePlanRepository implements PlanRepository {
  bool failNext = false;

  @override
  Future<List<EmployeeInfo>> employees() async => MockOrg.employees;

  @override
  Future<WeeklyPlan?> currentWeek() async {
    if (failNext) throw ServerUnavailableException('offline');
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return MockOrg.week(monday);
  }

  @override
  Future<WeeklyPlan> generateWeek(DateTime weekStart) async => MockOrg.week(weekStart);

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

final employeesProvider = FutureProvider<List<EmployeeInfo>>((ref) async {
  final repo = ref.watch(repositoryProvider);
  try {
    return await repo.employees();
  } on ServerUnavailableException {
    return MockOrg.employees;
  }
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
