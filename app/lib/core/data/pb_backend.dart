import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/club/domain/club.dart';
import '../../features/requests/domain/request.dart';
import '../../features/schedule/domain/plan.dart';
import '../util/lang.dart';
import 'backend.dart';

/// PocketBase records (plan §11) and the engine's HTTP API (docs/api.md).
class PbBackend implements Backend {
  /// With [prefs] the session is kept on the device (shared_preferences
  /// has an implementation on every platform the app is built for), so a
  /// restart does not ask for the password again.
  PbBackend(String pbUrl, String engineUrl, {SharedPreferences? prefs})
      : pb = PocketBase(pbUrl, authStore: prefs == null ? null : _deviceStore(prefs)),
        _engine = Uri.parse(engineUrl.endsWith('/') ? engineUrl : '$engineUrl/') {
    pb.authStore.onChange.listen((_) => _emitSession());
  }

  /// Key of the stored session in the device's preferences.
  static const authKey = 'pb_auth';

  static AuthStore _deviceStore(SharedPreferences prefs) => AsyncAuthStore(
        save: (data) async => prefs.setString(authKey, data),
        clear: () async => prefs.remove(authKey),
        initial: prefs.getString(authKey),
      );

  final PocketBase pb;
  final Uri _engine;
  final _sessionCtl = StreamController<Session?>.broadcast();
  final _changes = StreamController<String>.broadcast();
  Session? _session;
  Club? _club;
  final _unsubs = <UnsubscribeFunc>[];

  @override
  bool get isFake => false;

  // ------------------------------------------------------------------ auth
  @override
  Session? get session => _session;

  @override
  Stream<Session?> get sessionChanges => _sessionCtl.stream;

  Future<void> _emitSession() async {
    final rec = pb.authStore.record;
    if (rec == null || !pb.authStore.isValid) {
      _session = null;
      _club = null;
      _sessionCtl.add(null);
      return;
    }
    final empId = rec.getStringValue('employee');
    final engineId = empId.isEmpty ? null : empId;
    _session = Session(
      userId: rec.id,
      name: rec.getStringValue('name'),
      email: rec.getStringValue('email'),
      role: rec.getStringValue('role') == 'manager' ? UserRole.manager : UserRole.employee,
      businessId: rec.getStringValue('business').isEmpty ? null : rec.getStringValue('business'),
      employeeId: engineId,
      token: pb.authStore.token,
    );
    _sessionCtl.add(_session);
  }

  @override
  Future<Session> signIn(String email, String password) async {
    try {
      await pb.collection('users').authWithPassword(email, password);
    } on ClientException catch (e) {
      throw _err(e);
    }
    await _emitSession();
    await _subscribe();
    return _session!;
  }

  @override
  Future<void> restore() async {
    if (!pb.authStore.isValid) {
      if (pb.authStore.token.isNotEmpty) pb.authStore.clear();
      return;
    }
    try {
      // Also brings the account's current role and business.
      await pb.collection('users').authRefresh();
    } on ClientException catch (e) {
      // The server no longer knows this session: sign in again. When the
      // server cannot be reached the session stays, and the screens say so.
      if (e.statusCode != 0) {
        pb.authStore.clear();
        return;
      }
    }
    await _emitSession();
    await _subscribe();
  }

  @override
  Future<Session> signUpManager({
    required String name,
    required String email,
    required String password,
    required String businessName,
    required bool withSample,
  }) async {
    try {
      await pb.collection('users').create(body: {
        'name': name,
        'email': email,
        'password': password,
        'passwordConfirm': password,
        'role': 'manager',
      });
      await pb.collection('users').authWithPassword(email, password);
      final uid = pb.authStore.record!.id;
      final sample = await _engineGet('sample');
      final settings = _sampleSettings(sample);
      final staff = withSample
          ? [for (final e in sample['employees'] as List) (e as Map).cast<String, dynamic>()]
          : const <Map<String, dynamic>>[];
      final biz = await pb.collection('businesses').create(body: {
        'name': businessName,
        'owner': uid,
        'settings': settings,
      });
      await pb.collection('users').update(uid, body: {'business': biz.id});
      if (staff.isNotEmpty) {
        // One atomic request, so a half-seeded club cannot happen.
        final batch = pb.createBatch();
        for (final e in staff) {
          batch.collection('employees').create(body: _employeeBody(biz.id, e));
        }
        await batch.send();
      }
      await pb.collection('users').authRefresh();
    } on ClientException catch (e) {
      throw _err(e);
    }
    await _emitSession();
    await _subscribe();
    return _session!;
  }

  Map<String, dynamic> _employeeBody(String biz, Map<String, dynamic> e) => {
        'business': biz,
        'display_name': e['display_name'],
        'role': e['role'],
        'positions': e['positions'],
        'primary': e['primary'],
        'experience': e['experience'],
        'is_key': e['is_key'] ?? false,
        'planned': e['planned'] ?? true,
        'tags': e['tags'] ?? const [],
        'active': true,
      };

  Map<String, dynamic> _sampleSettings(Map<String, dynamic> sample) =>
      (sample['settings'] as Map).cast<String, dynamic>();

  @override
  Future<void> signOut() async {
    for (final u in _unsubs) {
      try {
        await u();
      } catch (_) {}
    }
    _unsubs.clear();
    pb.authStore.clear();
  }

  Future<void> _subscribe() async {
    if (_unsubs.isNotEmpty) return;
    for (final c in ['schedules', 'requests', 'employees', 'overtime_log']) {
      try {
        _unsubs.add(await pb.collection(c).subscribe('*', (_) => _changes.add(c)));
      } catch (_) {}
    }
  }

  // --------------------------------------------------------------- records
  @override
  Stream<String> get changes => _changes.stream;

  String get _biz => _session?.businessId ?? '';

  /// Staff records as PocketBase returned them; the engine takes them as-is.
  List<Map<String, dynamic>> _staffRecords = const [];
  Map<String, dynamic> _settings = const {};

  /// The business data every engine call carries (docs/api.md).
  Map<String, dynamic> get _businessData => {
        'business': _biz,
        'employees': _staffRecords,
        'settings': _settings,
      };

  @override
  Future<Club> loadClub() async {
    try {
      final biz = await pb.collection('businesses').getOne(_biz);
      final storedSettings = biz.get<Map<String, dynamic>>('settings', const {});
      final settings = storedSettings.isEmpty ? _sampleSettings(await _engineGet('sample')) : storedSettings;
      final all = await pb.collection('employees').getFullList(filter: 'business = "$_biz"', sort: 'created');
      final emps = [for (final r in all) if (r.getBoolValue('active')) r];
      _staffRecords = [for (final r in emps) r.toJson()];
      _settings = settings;
      final employees = [for (final r in emps) _employee(r)];
      return _club = Club(
        id: biz.id,
        name: biz.getStringValue('name'),
        config: ClubConfig.fromSettings(settings),
        employees: employees,
      );
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  Employee _employee(RecordModel r) => Employee(
            id: r.id,
            name: r.getStringValue('display_name'),
            role: r.getStringValue('role'),
            positions: r.getListValue<String>('positions'),
            primary: r.getStringValue('primary').isEmpty ? null : r.getStringValue('primary'),
            experience: r.getIntValue('experience'),
            isKey: r.getBoolValue('is_key'),
            planned: r.data.containsKey('planned') ? r.getBoolValue('planned') : r.getStringValue('role') != 'OWNER',
            tags: r.getListValue<String>('tags'),
            recordId: r.id,
            active: r.getBoolValue('active'),
          );

  // -------------------------------------------------------------- settings
  @override
  Future<List<Employee>> staff() async {
    try {
      final all = await pb.collection('employees').getFullList(filter: 'business = "$_biz"', sort: 'created');
      return [for (final r in all) _employee(r)];
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<Employee> saveEmployee(Employee e, {bool asNew = false}) async {
    final body = {
      'business': _biz,
      'display_name': e.name,
      'role': e.role,
      'positions': e.positions,
      'primary': e.primary ?? '',
      'experience': e.experience,
      'is_key': e.isKey,
      'planned': e.planned,
      'tags': e.tags,
      'active': e.active,
    };
    try {
      final r = asNew
          ? await pb.collection('employees').create(body: body)
          : await pb.collection('employees').update(e.id, body: body);
      _changes.add('employees');
      return _employee(r);
    } on ClientException catch (err) {
      throw _err(err);
    }
  }

  @override
  Future<void> renameBusiness(String name) async {
    try {
      await pb.collection('businesses').update(_biz, body: {'name': name});
      _changes.add('employees');
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<Map<String, String>> accounts() async {
    try {
      final users = await pb.collection('users').getFullList(filter: 'business = "$_biz"');
      return {
        for (final u in users)
          if (u.getStringValue('employee').isNotEmpty) u.getStringValue('employee'): u.getStringValue('email'),
      };
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<void> createEmployeeAccount(Employee e, String email, String password) async {
    try {
      await pb.collection('users').create(body: {
        'email': email,
        'password': password,
        'passwordConfirm': password,
        'name': e.name,
        'role': 'employee',
        'business': _biz,
        'employee': e.id,
      });
      _changes.add('employees');
    } on ClientException catch (err) {
      throw _err(err);
    }
  }

  Schedule _schedule(RecordModel r) => Schedule(
        id: r.id,
        weekStart: dateOnly(DateTime.parse(r.getStringValue('week_start'))),
        status: r.getStringValue('status') == 'published' ? ScheduleStatus.published : ScheduleStatus.draft,
        version: r.getIntValue('version'),
        plan: WeekPlan.fromJson(r.get<Map<String, dynamic>>('plan')),
        evaluation: r.data['evaluation'] is Map
            ? Evaluation.fromJson((r.data['evaluation'] as Map).cast())
            : null,
        violations: [
          for (final v in (r.data['violations'] is List ? r.data['violations'] as List : const []))
            Violation.fromJson((v as Map).cast()),
        ],
        solverInfo: r.data['solver_info'] is Map ? (r.data['solver_info'] as Map).cast() : const {},
        createdBy: r.getStringValue('created_by'),
        updated: DateTime.tryParse(r.getStringValue('updated'))?.toLocal(),
      );

  @override
  Future<List<Schedule>> schedules() async {
    try {
      final list = await pb.collection('schedules').getFullList(filter: 'business = "$_biz"', sort: 'week_start,version');
      return [for (final r in list) _schedule(r)];
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<Schedule> saveSchedule(Schedule s, {bool asNew = false}) async {
    final body = {
      'business': _biz,
      'week_start': isoDate(s.weekStart),
      'status': s.published ? 'published' : 'draft',
      'version': s.version,
      'plan': s.plan.toJson(),
      'evaluation': s.evaluation?.toJson(),
      'violations': [for (final v in s.violations) v.toJson()],
      'solver_info': s.solverInfo,
      'created_by': _session?.userId,
    };
    try {
      final r = asNew
          ? await pb.collection('schedules').create(body: body)
          : await pb.collection('schedules').update(s.id, body: body);
      return _schedule(r);
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  String? _empRecord(String? engineId) =>
      engineId == null ? null : _club?.byId(engineId)?.recordId ?? engineId;
  String? _empEngine(String recordId) {
    if (recordId.isEmpty) return null;
    return _club?.employees.where((e) => e.recordId == recordId).firstOrNull?.id ?? recordId;
  }

  ShiftRequest _request(RecordModel r) => ShiftRequest(
        id: r.id,
        employeeId: _empEngine(r.getStringValue('employee')) ?? '',
        counterpartId: _empEngine(r.getStringValue('counterpart')),
        rawText: r.getStringValue('raw_text'),
        source: switch (r.getStringValue('source')) {
          'share' => RequestSource.share,
          'manager' => RequestSource.manager,
          _ => RequestSource.app,
        },
        parsed: r.data['parsed'] is Map ? ParsedRequest.fromJson((r.data['parsed'] as Map).cast()) : null,
        status: statusFrom(r.getStringValue('status')),
        check: r.data['validation'] is Map ? RequestCheck.fromJson((r.data['validation'] as Map).cast()) : null,
        explanation: r.getStringValue('explanation').isEmpty ? null : r.getStringValue('explanation'),
        decidedBy: r.getStringValue('decided_by').isEmpty ? null : r.getStringValue('decided_by'),
        decidedAt: DateTime.tryParse(r.getStringValue('decided_at')),
        created: DateTime.tryParse(r.getStringValue('created'))?.toLocal() ?? DateTime.now(),
      );

  @override
  Future<List<ShiftRequest>> requests() async {
    try {
      _club ??= await loadClub();
      final list = await pb.collection('requests').getFullList(filter: 'business = "$_biz"', sort: '-created');
      return [for (final r in list) _request(r)];
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<ShiftRequest> saveRequest(ShiftRequest r, {bool asNew = false}) async {
    _club ??= await loadClub();
    final body = {
      'business': _biz,
      'employee': _empRecord(r.employeeId),
      'counterpart': _empRecord(r.counterpartId) ?? '',
      'raw_text': r.rawText,
      'source': r.source.name,
      'parsed': r.parsed?.toJson(),
      'status': statusCode(r.status),
      'validation': r.check?.toJson(),
      'explanation': r.explanation ?? '',
      if (r.decidedBy != null) 'decided_by': r.decidedBy,
      if (r.decidedAt != null) 'decided_at': r.decidedAt!.toUtc().toIso8601String(),
    };
    try {
      final rec = asNew
          ? await pb.collection('requests').create(body: body)
          : await pb.collection('requests').update(r.id, body: body);
      return _request(rec);
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<void> setRequestStatus(String id, RequestStatus status) async {
    try {
      await pb.collection('requests').update(id, body: {'status': statusCode(status)});
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<List<OvertimeEntry>> overtimeLog() async {
    try {
      _club ??= await loadClub();
      final list = await pb.collection('overtime_log').getFullList(filter: 'business = "$_biz"');
      return [
        for (final r in list)
          OvertimeEntry(_empEngine(r.getStringValue('employee')) ?? '',
              DateTime.parse(r.getStringValue('date')), r.getDoubleValue('hours')),
      ];
    } on ClientException catch (e) {
      throw _err(e);
    }
  }

  @override
  Future<void> audit(String action, String target, Map<String, dynamic> diff) async {
    try {
      await pb.collection('audit_log').create(body: {
        'business': _biz,
        'actor': _session?.userId,
        'action': action,
        'target': target,
        'diff': diff,
      });
    } catch (_) {
      // The audit trail must not block the user's action; a failure here
      // shows up as a missing row, which the manager can see.
    }
  }

  // ---------------------------------------------------------------- engine
  Future<Map<String, dynamic>> _enginePost(String path, Map<String, dynamic> body) async {
    final http.Response res;
    try {
      res = await http
          .post(_engine.resolve(path),
              headers: {'Authorization': 'Bearer ${pb.authStore.token}', 'Content-Type': 'application/json'},
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 90));
    } catch (_) {
      throw BackendError(AppLang.l10n.errEngineUnreachable);
    }
    return _decode(res, path);
  }

  Future<Map<String, dynamic>> _engineGet(String path) async {
    final http.Response res;
    try {
      res = await http.get(_engine.resolve(path),
          headers: {'Authorization': 'Bearer ${pb.authStore.token}'}).timeout(const Duration(seconds: 30));
    } catch (_) {
      throw BackendError(AppLang.l10n.errEngineUnreachable);
    }
    return _decode(res, path);
  }

  Map<String, dynamic> _decode(http.Response res, String path) {
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(res.bodyBytes));
    } on FormatException {
      // The engine or a proxy can return an empty or non-JSON response.
    }
    if (res.statusCode < 400 && decoded is Map<String, dynamic>) return decoded;
    final detail = decoded is Map ? decoded['detail'] : null;
    final message = detail is String ? detail : '';
    final l = AppLang.l10n;
    final fallback = switch (path) {
      'solve' => l.errSolve,
      'parse-request' => l.errParseRequest,
      'validate' || 'repair' => l.errCheckPlan,
      _ => l.errEngine,
    };
    throw BackendError(switch (res.statusCode) {
      401 => l.errSessionExpired,
      403 => l.errManagerOnly,
      422 when message.startsWith('invalid business data: duplicate employee name ') =>
        l.errDuplicateStaffName,
      429 => message.contains('solve') ? l.errSolveLimit : l.errLlmLimit,
      _ => fallback,
    }, status: res.statusCode);
  }

  @override
  Future<SolveResult> solve(WeekContext week, {String method = 'memetic_ga', int seed = 0}) async =>
      SolveResult.fromJson(await _enginePost('solve', {'week': week.toJson(), 'method': method, 'seed': seed, ..._businessData}));

  @override
  Future<List<Violation>> validate(WeekPlan plan) async {
    _club ??= await loadClub();
    final j = await _enginePost('validate', {...plan.toJson(), ..._businessData});
    return [for (final v in (j['violations'] as List? ?? const [])) Violation.fromJson((v as Map).cast())];
  }

  @override
  Future<List<FatigueReading>> fatigue(WeekContext week, WeekPlan plan) async {
    final club = _club ??= await loadClub();
    // An older plan can still contain assignments of staff who have left.
    final ids = club.employees.map((e) => e.id).toSet();
    final activePlan = WeekPlan(plan.weekStart, {
      for (final id in plan.cells.keys)
        if (ids.contains(id)) id: plan.cells[id]!,
    });
    final j = await _enginePost('fatigue', {...activePlan.toJson(), 'week': week.toJson(), ..._businessData});
    return [for (final row in j['fatigue'] as List) FatigueReading.fromJson((row as Map).cast())];
  }

  @override
  Future<Evaluation?> evaluate(WeekContext week, WeekPlan plan) async {
    _club ??= await loadClub();
    final j = await _enginePost('validate', {...plan.toJson(), 'week': week.toJson(), ..._businessData});
    return j['evaluation'] is Map ? Evaluation.fromJson((j['evaluation'] as Map).cast()) : null;
  }

  @override
  Future<RepairResult> repair(WeekContext week, WeekPlan plan, Map<String, dynamic> event) async {
    final j = await _enginePost('repair', {'week': week.toJson(), 'plan': plan.toJson(), 'event': event, ..._businessData});
    return RepairResult(
      WeekPlan.fromJson((j['plan'] as Map).cast()),
      [for (final d in (j['diff'] as List? ?? const [])) DiffRow.fromJson((d as Map).cast())],
      j['accepted'] as bool? ?? false,
      [for (final v in (j['violations'] as List? ?? const [])) Violation.fromJson((v as Map).cast())],
    );
  }

  @override
  Future<ParsedRequest> parseRequest(String message, String sender, DateTime sentAt) async =>
      ParsedRequest.fromJson(await _enginePost('parse-request', {
        'message': message,
        'sender': sender,
        'sent_at': sentAt.toIso8601String().split('.').first,
        // the English interface gets its clarification question in English
        if (AppLang.en) 'lang': 'en',
      }));

  @override
  Future<String> explain(Map<String, dynamic> facts) async {
    final j = await _enginePost('explain', {'facts': facts, if (AppLang.en) 'lang': 'en'});
    return j['text'] as String? ?? '';
  }

  BackendError _err(ClientException e) {
    final l = AppLang.l10n;
    if (e.statusCode == 0) return BackendError(l.errServerUnreachable);
    final msg = e.response['message'];
    return BackendError(switch (e.statusCode) {
      400 when '$msg'.contains('authenticate') => l.errWrongLogin,
      // The server words its refusals in English; the screen says them in
      // its own language.
      400 => l.errBadRequest,
      403 => l.errForbidden,
      404 => l.errNotFound,
      _ => l.errServer,
    }, status: e.statusCode);
  }
}
