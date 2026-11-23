import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:pocketbase/pocketbase.dart';

import '../../features/club/domain/club.dart';
import '../../features/requests/domain/request.dart';
import '../../features/schedule/domain/plan.dart';
import 'backend.dart';

/// PocketBase records (plan §11) and the engine's HTTP API (docs/api.md).
class PbBackend implements Backend {
  PbBackend(String pbUrl, String engineUrl)
      : pb = PocketBase(pbUrl),
        _engine = Uri.parse(engineUrl.endsWith('/') ? engineUrl : '$engineUrl/') {
    pb.authStore.onChange.listen((_) => _emitSession());
  }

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
    String? engineId;
    final empId = rec.getStringValue('employee');
    if (empId.isNotEmpty) {
      try {
        final emp = await pb.collection('employees').getOne(empId);
        engineId = _engineId(emp);
      } catch (_) {}
    }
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
      Map<String, dynamic> settings = const {};
      List<Map<String, dynamic>> staff = const [];
      if (withSample) {
        final sample = await _engineGet('sample');
        settings = (sample['settings'] ?? sample) as Map<String, dynamic>;
        staff = [for (final e in (sample['employees'] ?? settings['employees']) as List) (e as Map).cast()];
      }
      final biz = await pb.collection('businesses').create(body: {
        'name': businessName,
        'owner': uid,
        'settings': settings,
      });
      await pb.collection('users').update(uid, body: {'business': biz.id});
      for (final e in staff) {
        await pb.collection('employees').create(body: _employeeBody(biz.id, e));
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
        'code': e['id'],
        'display_name': e['name'],
        'role': e['role'],
        'positions': e['positions'],
        'primary': e['primary'],
        'experience': e['experience'],
        'is_key': e['is_key'] ?? false,
        'planned': e['planned'] ?? true,
        'tags': e['tags'] ?? const [],
        'active': true,
      };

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

  static String _engineId(RecordModel r) {
    final code = r.getStringValue('code');
    return code.isNotEmpty ? code : r.id;
  }

  @override
  Future<Club> loadClub() async {
    try {
      final biz = await pb.collection('businesses').getOne(_biz);
      final settings = (biz.get<Map<String, dynamic>>('settings', const {}));
      final emps = await pb.collection('employees').getFullList(filter: 'business = "$_biz"');
      final employees = [
        for (final r in emps)
          Employee(
            id: _engineId(r),
            name: r.getStringValue('display_name'),
            role: r.getStringValue('role'),
            positions: r.getListValue<String>('positions'),
            primary: r.getStringValue('primary').isEmpty ? null : r.getStringValue('primary'),
            experience: r.getIntValue('experience'),
            isKey: r.getBoolValue('is_key'),
            planned: r.data.containsKey('planned') ? r.getBoolValue('planned') : r.getStringValue('role') != 'OWNER',
            tags: r.getListValue<String>('tags'),
            recordId: r.id,
            userId: r.getStringValue('user'),
          ),
      ];
      final order = {for (final (i, e) in employees.indexed) e.id: i};
      employees.sort((a, b) => a.id.compareTo(b.id) != 0 ? a.id.compareTo(b.id) : order[a.id]! - order[b.id]!);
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
        updated: DateTime.tryParse(r.getStringValue('updated')),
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
      throw const BackendError('Planlama motoruna ulaşılamadı.');
    }
    return _decode(res);
  }

  Future<Map<String, dynamic>> _engineGet(String path) async {
    final http.Response res;
    try {
      res = await http.get(_engine.resolve(path),
          headers: {'Authorization': 'Bearer ${pb.authStore.token}'}).timeout(const Duration(seconds: 30));
    } catch (_) {
      throw const BackendError('Planlama motoruna ulaşılamadı.');
    }
    return _decode(res);
  }

  Map<String, dynamic> _decode(http.Response res) {
    final body = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 400) {
      String msg = body;
      try {
        final d = jsonDecode(body);
        if (d is Map && d['detail'] != null) msg = '${d['detail']}';
      } catch (_) {}
      throw BackendError(switch (res.statusCode) {
        401 => 'Oturumun süresi dolmuş, yeniden giriş yap.',
        403 => 'Bu işlem yalnız yöneticiye açık.',
        429 => msg,
        _ => 'Motor hatası (${res.statusCode}): $msg',
      }, status: res.statusCode);
    }
    return (jsonDecode(body) as Map).cast<String, dynamic>();
  }

  @override
  Future<SolveResult> solve(WeekContext week, {String method = 'ga', int seed = 0}) async =>
      SolveResult.fromJson(await _enginePost('solve', {'week': week.toJson(), 'method': method, 'seed': seed}));

  @override
  Future<List<Violation>> validate(WeekPlan plan) async {
    final j = await _enginePost('validate', plan.toJson());
    return [for (final v in (j['violations'] as List? ?? const [])) Violation.fromJson((v as Map).cast())];
  }

  @override
  Future<RepairResult> repair(WeekContext week, WeekPlan plan, Map<String, dynamic> event) async {
    final j = await _enginePost('repair', {'week': week.toJson(), 'plan': plan.toJson(), 'event': event});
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
      }));

  @override
  Future<String> explain(Map<String, dynamic> facts) async {
    final j = await _enginePost('explain', {'facts': facts});
    return j['text'] as String? ?? '';
  }

  BackendError _err(ClientException e) {
    if (e.statusCode == 0) return const BackendError('Sunucuya ulaşılamadı. Bağlantını kontrol et.');
    final msg = e.response['message'];
    return BackendError(switch (e.statusCode) {
      400 when '$msg'.contains('authenticate') => 'E-posta ya da parola yanlış.',
      400 => 'İstek reddedildi: $msg',
      403 => 'Bu işlem için yetkin yok.',
      404 => 'Kayıt bulunamadı.',
      _ => 'Sunucu hatası (${e.statusCode}).',
    }, status: e.statusCode);
  }
}
