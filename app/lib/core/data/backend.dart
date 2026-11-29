/// The app's single seam to the outside world: PocketBase records and the
/// engine's HTTP API. The UI talks to this interface only; [FakeBackend]
/// serves the sample club from memory, [PbBackend] the real servers.
library;

import '../../features/club/domain/club.dart';
import '../../features/requests/domain/request.dart';
import '../../features/schedule/domain/plan.dart';
import '../util/lang.dart';

enum UserRole { manager, employee }

class Session {
  const Session({
    required this.userId,
    required this.name,
    required this.email,
    required this.role,
    this.businessId,
    this.employeeId,
    this.token = '',
  });

  final String userId;
  final String name;
  final String email;
  final UserRole role;
  final String? businessId;

  /// Engine id (e.g. e16) of the employee this account belongs to.
  final String? employeeId;
  final String token;

  bool get isManager => role == UserRole.manager;
}

class Club {
  const Club({required this.id, required String name, required this.config, required this.employees})
      : storedName = name;
  final String id;

  /// The business name as the record holds it.
  final String storedName;

  /// The name on screen. The sample club's placeholder name ("Örnek Beach
  /// Club", written by the app at sign-up) is a word, not a name, so it
  /// follows the language; a name the manager typed is shown as typed.
  String get name => sampleNames.contains(storedName) ? AppLang.l10n.sampleBusinessName : storedName;

  static const sampleNames = {'Örnek Beach Club', 'Sample Beach Club'};
  final ClubConfig config;
  final List<Employee> employees;

  Employee? byId(String? id) => employees.where((e) => e.id == id).firstOrNull;
  Employee? byName(String? name) {
    if (name == null) return null;
    final n = name.toLowerCase();
    final exact = employees.where((e) => e.name.toLowerCase() == n).firstOrNull;
    if (exact != null) return exact;
    // Messages are often typed without Turkish letters ("Oguz", "Irem"):
    // accept that spelling when it points to one person only.
    final loose = employees.where((e) => _plain(e.name) == _plain(name)).toList();
    return loose.length == 1 ? loose.first : null;
  }

  static String _plain(String s) {
    const from = 'çğıöşüâîûÇĞİÖŞÜI', to = 'cgiosuaiucgiosui';
    final b = StringBuffer();
    for (final r in s.runes) {
      final c = String.fromCharCode(r);
      final i = from.indexOf(c);
      b.write(i < 0 ? c.toLowerCase() : to[i]);
    }
    return b.toString();
  }

  Employee? get owner => employees.where((e) => e.isOwner).firstOrNull;
  List<Employee> get planned => [for (final e in employees) if (e.planned && !e.isOwner) e];

  /// The owner sits outside the roster. The two paired days-off rules need
  /// two cashiers, a dishwasher and a bartender in the active team.
  bool get needsTeamSetup {
    final roles = planned.map((e) => e.role).toList();
    return owner == null ||
        roles.where((role) => role == 'CASHIER').length < 2 ||
        !roles.contains('DISHWASHER') ||
        !roles.contains('BARTENDER');
  }
}

class OvertimeEntry {
  const OvertimeEntry(this.employeeId, this.date, this.hours);
  final String employeeId;
  final DateTime date;
  final double hours;
}

/// Week context the engine needs besides the plan (docs/api.md /solve).
class WeekContext {
  const WeekContext({
    required this.weekStart,
    this.approvedLeaves = const {},
    this.seasonOtSoFar = const {},
    this.prevTail,
  });
  final DateTime weekStart;
  final Map<String, List<int>> approvedLeaves;
  final Map<String, double> seasonOtSoFar;
  final Map<String, List<int>>? prevTail;

  Map<String, dynamic> toJson() => {
        'week_start': isoDate(weekStart),
        'event_nights': <String, int>{},
        'approved_leaves': approvedLeaves,
        'season_ot_so_far': seasonOtSoFar,
        if (prevTail != null) 'prev_tail': prevTail,
      };
}

class RepairResult {
  const RepairResult(this.plan, this.diff, this.accepted, this.violations);
  final WeekPlan plan;
  final List<DiffRow> diff;
  final bool accepted;
  final List<Violation> violations;
}

enum FatigueLevel { low, medium, high }

class FatigueReading {
  const FatigueReading({
    required this.employeeId,
    required this.score,
    required this.level,
    required this.weeklyHours,
    required this.consecutiveDays,
    required this.lateShifts,
    required this.strongestRule,
  });

  final String employeeId;
  final int score;
  final FatigueLevel level;
  final double weeklyHours;
  final int consecutiveDays;
  final int lateShifts;
  final String strongestRule;

  factory FatigueReading.fromJson(Map<String, dynamic> json) => FatigueReading(
        employeeId: json['employee_id'] as String,
        score: json['score'] as int,
        level: FatigueLevel.values.byName(json['level'] as String),
        weeklyHours: (json['weekly_hours'] as num).toDouble(),
        consecutiveDays: json['consecutive_days'] as int,
        lateShifts: json['late_shifts'] as int,
        strongestRule: json['strongest_rule'] as String,
      );
}

/// A readable failure for the UI (server down, rate limit, rights).
class BackendError implements Exception {
  const BackendError(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => message;
}

abstract interface class Backend {
  bool get isFake;

  // --- auth
  Session? get session;
  Stream<Session?> get sessionChanges;
  Future<Session> signIn(String email, String password);
  Future<Session> signUpManager({
    required String name,
    required String email,
    required String password,
    required String businessName,
    required bool withSample,
  });
  Future<void> signOut();

  /// Picks up the session this device kept from the last run, if the server
  /// still accepts it. Without one the app opens on the sign-in screen.
  Future<void> restore();

  // --- records
  Future<Club> loadClub();
  Future<List<Schedule>> schedules();
  Future<Schedule> saveSchedule(Schedule s, {bool asNew = false});
  Future<List<ShiftRequest>> requests();
  Future<ShiftRequest> saveRequest(ShiftRequest r, {bool asNew = false});

  /// Status-only update (the swap counterpart may change nothing else).
  Future<void> setRequestStatus(String id, RequestStatus status);
  Future<List<OvertimeEntry>> overtimeLog();
  Future<void> audit(String action, String target, Map<String, dynamic> diff);

  // --- settings (manager)
  /// All staff records, inactive ones included.
  Future<List<Employee>> staff();
  Future<Employee> saveEmployee(Employee e, {bool asNew = false});
  Future<void> renameBusiness(String name);

  /// Staff id -> e-mail of the account linked to it.
  Future<Map<String, String>> accounts();
  Future<void> createEmployeeAccount(Employee e, String email, String password);

  /// Fires when records change elsewhere (realtime), so screens reload.
  Stream<String> get changes;

  // --- engine
  Future<SolveResult> solve(WeekContext week, {String method = 'memetic_ga', int seed = 0});
  Future<List<Violation>> validate(WeekPlan plan);
  Future<List<FatigueReading>> fatigue(WeekContext week, WeekPlan plan);

  /// The week's figures of [plan] as the engine scores them: stored with
  /// every plan version, so each screen shows that version's own numbers.
  /// Null when there is no engine to ask (the sample backend).
  Future<Evaluation?> evaluate(WeekContext week, WeekPlan plan);
  Future<RepairResult> repair(WeekContext week, WeekPlan plan, Map<String, dynamic> event);
  Future<ParsedRequest> parseRequest(String message, String sender, DateTime sentAt);
  Future<String> explain(Map<String, dynamic> facts);
}
