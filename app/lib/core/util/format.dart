import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import 'lang.dart';

String two(int v) => v.toString().padLeft(2, '0');

/// Clock time on this device: server timestamps arrive in UTC.
String hm(DateTime t) {
  final l = t.toLocal();
  return '${two(l.hour)}:${two(l.minute)}';
}

String hmMinutes(int minuteOfDay) => '${two(minuteOfDay ~/ 60)}:${two(minuteOfDay % 60)}';

String localeOf(BuildContext c) => Localizations.localeOf(c).languageCode;

/// Uppercase in the language on screen: in Turkish i/İ and ı/I keep their
/// dots, in English an i becomes a plain I.
String upperTr(String s) =>
    AppLang.en ? s.toUpperCase() : s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

/// Uppercase in the language on screen: Turkish letters only in Turkish.
String upperOf(BuildContext c, String s) => localeOf(c) == 'tr' ? upperTr(s) : s.toUpperCase();

List<String> dayShort(L10n l) => [l.dMon, l.dTue, l.dWed, l.dThu, l.dFri, l.dSat, l.dSun];
List<String> dayLong(L10n l) => [l.dlMon, l.dlTue, l.dlWed, l.dlThu, l.dlFri, l.dlSat, l.dlSun];

String monthName(BuildContext c, DateTime d) => DateFormat.MMMM(localeOf(c)).format(d);

String dmHm(BuildContext c, DateTime t) {
  final l = t.toLocal();
  return '${l.day} ${DateFormat.MMM(localeOf(c)).format(l)} ${hm(l)}';
}

String weekRangeShort(L10n l, DateTime? w) {
  if (w == null) return '';
  final e = w.add(const Duration(days: 6));
  if (AppLang.en) {
    final m = DateFormat.MMM('en');
    return w.month == e.month ? '${w.day}–${e.day} ${m.format(e)}' : '${w.day} ${m.format(w)}–${e.day} ${m.format(e)}';
  }
  return '${w.day}.${two(w.month)}–${e.day}.${two(e.month)}';
}

/// A day on a chart axis: "20.07" in Turkish, "20 Jul" in English.
String dayMonthShort(DateTime d) =>
    AppLang.en ? '${d.day} ${DateFormat.MMM('en').format(d)}' : '${d.day}.${two(d.month)}';

/// ISO week number (weeks start Monday).
int isoWeek(DateTime d) {
  final thursday = d.add(Duration(days: 3 - ((d.weekday + 6) % 7)));
  final firstThursday = DateTime(thursday.year, 1, 4);
  final week1Monday = firstThursday.subtract(Duration(days: (firstThursday.weekday + 6) % 7));
  return 1 + thursday.difference(week1Monday).inDays ~/ 7;
}

final _tryFmt = NumberFormat.decimalPattern('tr');
final _enFmt = NumberFormat.decimalPattern('en');

/// Turkish lira: "22.913 ₺" in Turkish, "₺22,913" in English.
String money(num v) => AppLang.en ? '₺${_enFmt.format(v.round())}' : '${_tryFmt.format(v.round())} ₺';

String hours(num v) => v == v.roundToDouble()
    ? '${v.round()}'
    : (AppLang.en ? v.toStringAsFixed(1) : v.toStringAsFixed(1).replaceAll('.', ','));
