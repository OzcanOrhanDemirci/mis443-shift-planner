library;

import '../data/models.dart';

/// Rich serverless demo data: the full 25-person roster with a
/// deterministic, realistic weekly plan, KPIs, requests and alerts.
/// Numbers mirror the engine's measured demo week (seed 10003) so the
/// UI shows plausible values until a live server exists.

class MockOrg {
  static final employees = <EmployeeInfo>[
    _e('e01', 'Hakan', 'Patron', ['CASH', 'OFFICE'], 3),
    _e('e02', 'Selin', 'İK', ['OFFICE'], 3),
    _e('e03', 'Mehmet', 'Şef', ['KITCHEN', 'DISH', 'BAR'], 3),
    _e('e04', 'Ayşe', 'Mutfak', ['KITCHEN', 'DISH', 'BAR'], 2),
    _e('e05', 'Burak', 'Mutfak', ['KITCHEN', 'DISH', 'BAR'], 2),
    _e('e06', 'Gökhan', 'Mutfak', ['KITCHEN', 'DISH', 'BAR'], 1),
    _e('e07', 'Hüseyin', 'Bulaşık', ['DISH'], 2),
    _e('e08', 'Deniz', 'Barmen', ['BAR'], 3),
    _e('e09', 'Elif', 'Kasiyer', ['CASH'], 3),
    _e('e10', 'Zeynep', 'Kasiyer', ['CASH'], 2),
    _e('e11', 'Merve', 'Karşılama', ['RECEPTION'], 2),
    _e('e12', 'Emre', 'Restoran', ['RESTAURANT'], 3),
    _e('e13', 'Ramazan', 'Güvenlik', ['SECURITY', 'GROUNDS', 'DISH'], 2),
    _e('e14', 'İsmail', 'Meydan', ['GROUNDS'], 2),
    _e('e15', 'Yusuf', 'Meydan', ['GROUNDS'], 1),
    _e('e16', 'Ali', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 3),
    _e('e17', 'Can', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 3),
    _e('e18', 'Ece', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 2),
    _e('e19', 'Mert', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 2),
    _e('e20', 'Buse', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 2),
    _e('e21', 'Oğuz', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 2),
    _e('e22', 'İrem', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 1),
    _e('e23', 'Kaan', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 1),
    _e('e24', 'Sinem', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 1),
    _e('e25', 'Tolga', 'Havuz', ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'], 1),
  ];

  static EmployeeInfo _e(String id, String name, String role, List<String> pos, int exp) =>
      EmployeeInfo(id: id, name: name, role: role, positions: pos, experience: exp);

  static EmployeeInfo byId(String id) =>
      employees.firstWhere((e) => e.id == id, orElse: () => employees.first);

  static String nameOf(String id) => byId(id).name;

  /// Deterministic realistic plan for the week of 2026-07-13 (peak July).
  static WeeklyPlan week(DateTime weekStart) {
    DateTime d(int i) => weekStart.add(Duration(days: i));
    final a = <Assignment>[];

    // role -> (shift pattern, position per day index, off day, overtime days)
    void put(String id, String Function(int) shift, String? Function(int) pos,
        {int off = -1, Map<int, int> ot = const {}}) {
      for (var i = 0; i < 7; i++) {
        final s = i == off ? 'OFF' : shift(i);
        a.add(Assignment(
          employeeId: id,
          date: d(i),
          shift: s,
          position: s == 'OFF' ? null : pos(i),
          overtimeH: s == 'MORNING' || s == 'EVENING' ? (ot[i] ?? 0) : 0,
        ));
      }
    }

    // kitchen (3/day: 1 morning + 2 evening; dishwasher covers DISH evenings)
    put('e03', (i) => i.isEven ? 'MORNING' : 'EVENING', (i) => 'KITCHEN', off: 2);
    put('e04', (i) => 'EVENING', (i) => 'KITCHEN', off: 4);
    put('e05', (i) => i < 3 ? 'MORNING' : 'EVENING', (i) => i < 3 ? 'KITCHEN' : 'DISH', off: 0);
    put('e06', (i) => 'EVENING', (i) => 'KITCHEN', off: 5);
    put('e07', (i) => 'EVENING', (i) => 'DISH', off: 1);
    put('e08', (i) => 'EVENING', (i) => 'BAR', off: 3, ot: {5: 2});

    // registers: morning LOW + evening MID; Sunday owner covers (H12 story)
    put('e09', (i) => 'MORNING', (i) => 'CASH', off: 3);
    put('e10', (i) => 'EVENING', (i) => 'CASH', off: 1);

    // fixed roles
    put('e02', (i) => 'MORNING', (i) => 'OFFICE', off: 5);
    put('e11', (i) => i >= 5 ? 'MORNING' : 'MORNING', (i) => 'RECEPTION', off: 3);
    put('e12', (i) => 'EVENING', (i) => 'RESTAURANT', off: 2, ot: {5: 2, 6: 1});
    put('e13', (i) => 'MORNING', (i) => 'SECURITY', off: 6);
    put('e14', (i) => 'MORNING', (i) => 'GROUNDS', off: 2);
    put('e15', (i) => 'EVENING', (i) => 'GROUNDS', off: 4);

    // pool team: floors/runner rotation + Saturday event night (5 people)
    // night team: Ali, Can, Ece, Mert, Elif(kasiyer) -> Sunday OFF
    const nightTeam = ['e16', 'e17', 'e18', 'e19', 'e09'];
    const poolPos = ['FLOOR_MID', 'FLOOR_LOW', 'RUNNER'];
    for (final id in ['e16', 'e17', 'e18', 'e19', 'e20', 'e21', 'e22', 'e23', 'e24', 'e25']) {
      final idx = int.parse(id.substring(1));
      final offDay = (idx * 3) % 5; // spread Mon-Fri
      final inNight = nightTeam.contains(id) || id == 'e09';
      put(id, (i) {
        if (inNight && i == 5) return 'NIGHT';
        if (inNight && i == 6) return 'OFF';
        return i.isEven ? 'MORNING' : 'EVENING';
      }, (i) {
        if (i == 5 && inNight) return poolPos[idx % 3];
        return poolPos[(idx + i) % 3];
      }, off: offDay, ot: inNight && idx % 3 == 0 ? {4: 1} : const {});
    }
    // Elif joins the night team Saturday (cashier requirement), rest as usual

    return WeeklyPlan(
      weekStart: weekStart,
      assignments: a,
      status: 'published',
      evaluation: {
        'metrics': {
          'legal_violations': 0,
          'operational_violations': 0,
          'understaffed_hours': 0,
          'overtime_hours': 8,
          'overtime_try': 2133.4,
          'night_premium_try': 6666.7,
          'owner_cash_hours': 5,
          'max_weekly_hours': 45,
          'n_over_45': 0,
          'n_over_50': 0,
          'n_over_55': 0,
          'objective_try': 48420,
          'real_cost_try': 8800,
          'key_person_gaps': 0,
          'runner_streak_violations': 0,
          'fairness_weekend_off_std': 0.35,
          'fairness_overtime_std': 0.9,
          'fairness_lowfloor_std': 0.8,
        }
      },
    );
  }

  /// KPI history for sparklines (last 8 weeks, improving trend).
  static const kpiObjective = [
    282000.0, 265000.0, 251000.0, 238000.0, 214000.0, 192000.0, 168000.0, 48420.0,
  ];
  static const kpiUnderstaffed = [198.0, 187.0, 175.0, 160.0, 142.0, 120.0, 96.0, 0.0];
  static const kpiOvertime = [7.4, 7.1, 6.8, 6.2, 5.4, 4.6, 3.9, 3.2];

  static final alerts = <DemoAlert>[
    DemoAlert(
      kind: 'ok',
      title: 'Denetçi temiz',
      body: 'Yayımlanan planda 0 yasal ihlal. Son kontrol 09:41.',
    ),
    DemoAlert(
      kind: 'info',
      title: 'Cumartesi etkinlik gecesi',
      body: 'Gece ekibi 5 kişi (1 kasiyer). Pazar dinlenmeleri planlandı.',
    ),
    DemoAlert(
      kind: 'warn',
      title: 'Patron kasada 5 saat',
      body: 'Pazar 13:30-16:30 kayıt açıldı; kasiyer izninde.',
    ),
    DemoAlert(
      kind: 'msg',
      title: 'Ece: "yarın gelemiyorum annem hastanede"',
      body: 'Çözümlendi: gelmeme · Cuma · onarım önerisi hazır.',
    ),
  ];

  static final requests = <DemoRequest>[
    DemoRequest(
      employee: 'Ece',
      raw: 'abi yarın gelemiyorum annem hastanede',
      intent: 'Gelmeme',
      date: 'Cuma',
      shift: 'Planlanan vardiyası',
      status: 'parse-ok',
    ),
    DemoRequest(
      employee: 'Mert',
      counterpart: 'Can',
      raw: 'cumartesi akşamını Can\'la değişsek olur mu',
      intent: 'Takas',
      date: 'Cmt ↔ Paz',
      shift: 'Akşam',
      status: 'karşı-taraf',
    ),
    DemoRequest(
      employee: 'Zeynep',
      raw: 'haftaya salı izin alabilir miyim düğün var',
      intent: 'İzin talebi',
      date: 'Salı (gelecek hafta)',
      shift: '-',
      status: 'onayda',
    ),
    DemoRequest(
      employee: 'Kaan',
      raw: 'bugün biraz geç kalcam',
      intent: 'Geç kalma',
      date: 'Bugün',
      shift: '-',
      status: 'bilgi',
    ),
  ];

  static const seasonOvertime = <String, double>{
    'e16': 38.0, // Ali
    'e12': 31.0, // Emre
    'e03': 24.0, // Mehmet
    'e08': 19.0, // Deniz
    'e09': 12.0, // Elif
  };
}

class DemoAlert {
  final String kind; // ok | info | warn | msg
  final String title;
  final String body;
  const DemoAlert({required this.kind, required this.title, required this.body});
}

class DemoRequest {
  final String employee;
  final String? counterpart;
  final String raw;
  final String intent;
  final String date;
  final String shift;
  final String status;
  const DemoRequest({
    required this.employee,
    this.counterpart,
    required this.raw,
    required this.intent,
    required this.date,
    required this.shift,
    required this.status,
  });
}
