/// Stand-ins for the engine's rule checker and message parser, used only by
/// [FakeBackend] so screens can be built and tried without the servers. The
/// real checks live in engine/src/shiftplanner (rules.py, llm/).
library;

import 'dart:ui' show Locale;

import '../../features/club/domain/club.dart';
import '../../features/requests/domain/request.dart';
import '../../features/schedule/domain/plan.dart';
import '../../l10n/app_localizations.dart';
import '../util/format.dart';
import 'backend.dart';
import 'fake_backend.dart' show foldTr;

class LocalRules {
  LocalRules(this.club);
  final Club club;

  static final _daysTr = dayShort(lookupL10n(const Locale('tr')));
  static final _daysEn = dayShort(lookupL10n(const Locale('en')));

  List<Violation> check(WeekPlan plan) {
    final out = <Violation>[];
    void add(String rule, String cat, String? eid, int? day, String tr, String en) {
      final e = club.byId(eid);
      out.add(Violation(
          rule: rule, category: cat, employeeId: eid, employeeName: e?.name, day: day, messageTr: tr, messageEn: en));
    }

    for (final e in club.planned) {
      final row = plan.cells[e.id];
      if (row == null) continue;
      var offs = 0, ot = 0;
      for (var d = 0; d < 7; d++) {
        final a = row[d];
        if (a.shift == Shift.off) offs++;
        ot += a.overtimeH;
        final position = a.position;
        if (a.shift.works && position != null && !e.positions.contains(position)) {
          final labelTr = club.config.positions[position]?.labelTr ?? position;
          final labelEn = ClubConfig.positionNamesEn[position] ?? position;
          add('H1', 'business', e.id, d, '${e.name}, ${_daysTr[d]}: $labelTr pozisyonunda çalışamaz.',
              '${e.name}, ${_daysEn[d]}: cannot work the $labelEn position.');
        }
        if (e.role == 'HR' && a.shift == Shift.evening) {
          add('H15', 'business', e.id, d, '${e.name}, ${_daysTr[d]}: İK yalnız sabah çalışır.',
              '${e.name}, ${_daysEn[d]}: HR works mornings only.');
        }
        if (d > 0 && row[d - 1].shift == Shift.night && a.shift != Shift.off) {
          add('H9', 'business', e.id, d, '${e.name}, ${_daysTr[d]}: gece vardiyasından sonraki gün izin olmalı.',
              '${e.name}, ${_daysEn[d]}: a day off must follow a night shift.');
        }
      }
      if (offs != 1) {
        add('H3', 'legal', e.id, null, '${e.name}: haftada tam bir izin günü olmalı ($offs var).',
            '${e.name}: exactly one weekly rest day required ($offs found).');
      }
      if (ot > club.config.otMaxWeek) {
        add('H14', 'business', e.id, null, '${e.name}: haftalık fazla mesai ${club.config.otMaxWeek} saati aşıyor ($ot).',
            '${e.name}: weekly overtime above ${club.config.otMaxWeek} h ($ot).');
      }
    }
    void sharedOff(String rule, List<String> roles, String tr, String en) {
      final people = club.planned.where((e) => roles.contains(e.role)).toList();
      for (var d = 0; d < 7; d++) {
        final off = people.where((e) => plan.at(e.id, d)?.shift == Shift.off).toList();
        if (off.length >= 2) {
          add(rule, 'business', off.first.id, d, '${_daysTr[d]}: $tr', '${_daysEn[d]}: $en');
        }
      }
    }

    sharedOff('H12', ['CASHIER'], 'iki kasiyer aynı gün izinli.', 'both cashiers off the same day.');
    sharedOff('H13', ['DISHWASHER', 'BARTENDER'], 'bulaşıkçı ve barmen aynı gün izinli.',
        'dishwasher and bartender off the same day.');
    return out;
  }
}

class LocalParser {
  LocalParser(this.club);
  final Club club;

  static const _dayWords = {
    'pazartesi': 1, 'sali': 2, 'carsamba': 3, 'persembe': 4, 'cuma': 5, 'cumartesi': 6, 'pazar': 7,
  };

  ParsedRequest parse(String message, String sender, DateTime sentAt) {
    final m = foldTr(message);
    ReqIntent intent = ReqIntent.other;
    if (RegExp(r'degis|takas').hasMatch(m)) {
      intent = ReqIntent.swap;
    } else if (RegExp(r'gelemiyorum|gelemicem|hasta|rapor').hasMatch(m)) {
      intent = ReqIntent.absence;
    } else if (RegExp(r'izin').hasMatch(m)) {
      intent = ReqIntent.leaveRequest;
    } else if (RegExp(r'gec kal').hasMatch(m)) {
      intent = ReqIntent.late;
    } else if (RegExp(r'ekstra|kalabilirim|mesai').hasMatch(m)) {
      intent = ReqIntent.overtimeOffer;
    }
    String? counterpart;
    for (final e in club.planned) {
      final n = foldTr(e.name);
      if (n != foldTr(sender) && RegExp('\\b$n').hasMatch(m)) counterpart = e.name;
    }
    final exprs = <String>[];
    final dates = <DateTime>[];
    final base = dateOnly(sentAt);
    final relativeDay = RegExp(r'yarin|bugun').firstMatch(m);
    if (relativeDay != null) {
      exprs.add(message.substring(relativeDay.start, relativeDay.end));
      dates.add(relativeDay.group(0) == 'yarin' ? base.add(const Duration(days: 1)) : base);
    } else {
      // longest names first so "cumartesi" wins over "cuma"
      final words = _dayWords.keys.toList()..sort((a, b) => b.length - a.length);
      for (final w in words) {
        final match = RegExp('(?:haftaya\\s+)?$w').firstMatch(m);
        if (match == null) continue;
        final target = _dayWords[w]!;
        final nextWeek = m.contains('haftaya');
        final delta = nextWeek ? 7 - base.weekday + target : (target - base.weekday - 1) % 7 + 1;
        exprs.add(message.substring(match.start, match.end));
        dates.add(base.add(Duration(days: delta)));
        break;
      }
    }
    String? shift;
    if (m.contains('aksam')) shift = 'EVENING';
    if (m.contains('sabah')) shift = 'MORNING';
    String? reason;
    if (RegExp(r'hasta|rapor').hasMatch(m)) reason = 'sick';
    if (RegExp(r'annem|babam|kuzen|aile|dugun').hasMatch(m)) reason = 'family';
    final clarify = intent == ReqIntent.other || (intent != ReqIntent.late && dates.isEmpty);
    return ParsedRequest(
      intent: intent,
      employee: sender,
      counterpart: intent == ReqIntent.swap ? counterpart : null,
      dateExpressions: exprs,
      resolvedDates: dates,
      shift: shift,
      reason: reason ?? (intent == ReqIntent.absence || intent == ReqIntent.leaveRequest ? 'personal' : null),
      urgency: dates.isEmpty
          ? null
          : dates.first == base
              ? 'same_day'
              : dates.first == base.add(const Duration(days: 1))
                  ? 'next_day'
                  : 'future',
      confidence: clarify ? .48 : .82,
      needsClarification: clarify,
      clarificationQuestion: clarify ? 'Hangi gün ve vardiya için?' : null,
      clarificationQuestionEn: clarify ? 'Which day and shift do you mean?' : null,
    );
  }
}
