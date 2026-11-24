/// The business and its staff: positions, floors, demand table, overtime
/// limits and wages. Parsed from the business `settings` JSON, which has the
/// same shape as the engine's scenario file (beach_club.json).
library;

import '../../../core/util/lang.dart';

enum Floor { up, mid, low }

Floor floorFromCode(String c) => switch (c) {
      'UP' => Floor.up,
      'LOW' => Floor.low,
      _ => Floor.mid,
    };

class Position {
  const Position(this.code, this.floor, this.labelTr);
  final String code;
  final Floor floor;
  final String labelTr;
}

class Employee {
  const Employee({
    required this.id,
    required this.name,
    required this.role,
    required this.positions,
    this.primary,
    this.experience = 1,
    this.isKey = false,
    this.planned = true,
    this.tags = const [],
    this.recordId,
    this.userId,
    this.active = true,
  });

  /// Engine id (e01..e25); plans refer to employees by this id.
  final String id;
  final String name;
  final String role;
  final List<String> positions;
  final String? primary;
  final int experience;
  final bool isKey;
  final bool planned;
  final List<String> tags;

  /// PocketBase record id of the employee and of the linked user, if any.
  final String? recordId;
  final String? userId;

  /// Inactive staff stay on record but are left out of planning.
  final bool active;

  bool get isOwner => role == 'OWNER';
  bool get isNightWatch => role == 'NIGHT_WATCH';

  /// The position shown next to the name: primary, else the first one.
  String? get mainPosition => primary ?? (positions.isEmpty ? null : positions.first);
  bool get isNewcomer => tags.contains('newcomer');
  String get initial => name.isEmpty ? '?' : String.fromCharCode(name.runes.first);

  factory Employee.fromScenario(Map<String, dynamic> j) => Employee(
        id: j['id'] as String,
        name: j['name'] as String,
        role: j['role'] as String,
        positions: [for (final p in j['positions'] as List) p as String],
        primary: j['primary'] as String?,
        experience: (j['experience'] as num?)?.toInt() ?? 1,
        isKey: j['is_key'] as bool? ?? false,
        planned: j['planned'] as bool? ?? true,
        tags: [for (final t in (j['tags'] as List? ?? const [])) t as String],
      );

  Map<String, dynamic> toScenario() => {
        'id': id,
        'name': name,
        'role': role,
        'positions': positions,
        'primary': primary,
        'experience': experience,
        'is_key': isKey,
        'planned': planned,
        'tags': tags,
      };

  Employee copyWith({String? id, String? recordId, String? userId, bool? active}) => Employee(
        id: id ?? this.id,
        name: name,
        role: role,
        positions: positions,
        primary: primary,
        experience: experience,
        isKey: isKey,
        planned: planned,
        tags: tags,
        recordId: recordId ?? this.recordId,
        userId: userId ?? this.userId,
        active: active ?? this.active,
      );
}

enum DayType { weekday, weekend, special }

/// Roster groups of the weekly table, in the order the concept shows them.
enum StaffGroup { kitchenBar, cashHost, floorPool, support }

class ClubConfig {
  ClubConfig({
    required this.name,
    required this.seasonStart,
    required this.seasonEnd,
    required this.specialDays,
    required this.peakMonths,
    required this.positions,
    required this.demand,
    required this.peakAdd,
    required this.otMaxDay,
    required this.otMaxWeek,
    required this.otSeasonCap,
    required this.otRateTry,
    required this.hourlyTry,
    required this.nightPremiumTry,
    required this.ownerCashTry,
    required this.raw,
  });

  final String name;
  final DateTime seasonStart;
  final DateTime seasonEnd;
  final Map<DateTime, String> specialDays;
  final List<int> peakMonths;
  final Map<String, Position> positions;

  /// day type -> position -> (morning, evening) headcount.
  final Map<DayType, Map<String, (int, int)>> demand;
  final List<Map<String, dynamic>> peakAdd;
  final int otMaxDay;
  final int otMaxWeek;
  final double otSeasonCap;
  final double otRateTry;
  final double hourlyTry;
  final double nightPremiumTry;
  final double ownerCashTry;

  /// The settings JSON as stored, for round trips.
  final Map<String, dynamic> raw;

  static const shiftHours = 7.5;
  static const slotCount = 13;

  /// Slot t covers [08:30 + t, 09:30 + t).
  static const firstSlotMinute = 8 * 60 + 30;

  factory ClubConfig.fromSettings(Map<String, dynamic> j) {
    DateTime d(String s) => DateTime.parse(s);
    final pos = <String, Position>{};
    (j['positions'] as Map<String, dynamic>).forEach((k, v) {
      final m = v as Map<String, dynamic>;
      pos[k] = Position(k, floorFromCode(m['floor'] as String), m['label_tr'] as String);
    });
    final dem = <DayType, Map<String, (int, int)>>{};
    final dj = j['demand'] as Map<String, dynamic>;
    for (final t in DayType.values) {
      final table = dj[t.name] as Map<String, dynamic>? ?? const {};
      dem[t] = {
        for (final e in table.entries)
          e.key: ((e.value as List)[0] as int, (e.value as List)[1] as int),
      };
    }
    final ot = j['overtime'] as Map<String, dynamic>;
    final wages = j['wages'] as Map<String, dynamic>;
    final weights = j['weights'] as Map<String, dynamic>? ?? const {};
    final season = j['season'] as Map<String, dynamic>;
    return ClubConfig(
      name: (j['meta'] as Map?)?['display_name'] as String? ?? 'Beach Club',
      seasonStart: d(season['start'] as String),
      seasonEnd: d(season['end'] as String),
      specialDays: {
        for (final s in (j['special_days'] as List? ?? const []))
          d((s as Map)['date'] as String): s['name'] as String,
      },
      peakMonths: [for (final m in (j['peak_months'] as List? ?? const [])) m as int],
      positions: pos,
      demand: dem,
      peakAdd: [
        for (final r in ((dj['peak_add'] as List?) ?? const [])) (r as Map).cast<String, dynamic>(),
      ],
      otMaxDay: (ot['max_per_day_h'] as num).toInt(),
      otMaxWeek: (ot['max_per_week_h'] as num).toInt(),
      otSeasonCap: (ot['season_cap_h'] as num).toDouble(),
      otRateTry: (ot['rate_per_hour_try'] as num).toDouble(),
      hourlyTry: (wages['hourly_try'] as num).toDouble(),
      nightPremiumTry: (wages['night_premium_try'] as num).toDouble(),
      ownerCashTry: (weights['owner_cash_per_hour_try'] as num?)?.toDouble() ?? 500,
      raw: j,
    );
  }

  DayType dayType(DateTime day) {
    final k = DateTime(day.year, day.month, day.day);
    if (specialDays.containsKey(k)) return DayType.special;
    if (day.weekday >= DateTime.saturday) return DayType.weekend;
    return DayType.weekday;
  }

  bool inSeason(DateTime day) =>
      !day.isBefore(seasonStart) && !day.isAfter(seasonEnd);

  bool isPeak(DateTime day) => peakMonths.contains(day.month);

  /// Per-shift headcount for one position on one day, peak adds included.
  (int, int) shiftDemand(DateTime day, String position) {
    if (!inSeason(day)) return (0, 0);
    final type = dayType(day);
    var (s, a) = demand[type]?[position] ?? (0, 0);
    if (isPeak(day)) {
      for (final r in peakAdd) {
        if (r['position'] != position) continue;
        if (!(r['day_types'] as List).contains(type.name)) continue;
        final add = (r['add'] as num).toInt();
        if (r['shift'] == 'MORNING') {
          s += add;
        } else {
          a += add;
        }
      }
    }
    return (s, a);
  }

  /// Required headcount of a position in a slot (AM = morning, PEAK = both,
  /// PM = evening), as the engine's calendar.demand_for_day.
  int demandAt(DateTime day, String position, int slot) {
    final (s, a) = shiftDemand(day, position);
    if (slot < 5) return s;
    if (slot < 8) return s + a;
    return a;
  }

  /// Total morning and evening headcount needed on a day.
  (int, int) dayShiftNeed(DateTime day) {
    var s = 0, a = 0;
    for (final p in positions.keys) {
      final (ps, pa) = shiftDemand(day, p);
      s += ps;
      a += pa;
    }
    return (s, a);
  }

  /// Floor where a position is worked; the morning register is downstairs.
  Floor floorOf(String position, {bool morning = false}) {
    if (position == 'CASH' && morning) return Floor.low;
    return positions[position]?.floor ?? Floor.mid;
  }

  /// The position's name in the language on screen. The settings carry the
  /// Turkish name; the English interface names the sample club's positions
  /// itself and shows the stored name for one it does not know.
  String label(String? position) {
    if (position == null) return '';
    if (AppLang.en && positionNamesEn.containsKey(position)) return positionNamesEn[position]!;
    return positions[position]?.labelTr ?? position;
  }

  static const positionNamesEn = {
    'KITCHEN': 'Kitchen',
    'DISH': 'Dishes',
    'BAR': 'Bar',
    'CASH': 'Register',
    'RECEPTION': 'Reception',
    'RESTAURANT': 'Restaurant',
    'SECURITY': 'Security',
    'GROUNDS': 'Grounds',
    'FLOOR_MID': 'Middle-floor waiter',
    'FLOOR_LOW': 'Lower-floor waiter',
    'RUNNER': 'Runner',
    'OFFICE': 'Office',
    'NIGHT_WATCH': 'Night watch',
  };

  static StaffGroup groupOf(Employee e) => switch (e.role) {
        'COOK' || 'DISHWASHER' || 'BARTENDER' => StaffGroup.kitchenBar,
        'CASHIER' || 'HOST' => StaffGroup.cashHost,
        'RESTAURANT_WAITER' || 'POOL' => StaffGroup.floorPool,
        _ => StaffGroup.support,
      };
}
