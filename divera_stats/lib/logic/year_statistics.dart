import '../models/alarm_model.dart';

/// Ein Kalendertag mit der Anzahl seiner Einsätze.
class DayCount {
  final DateTime day;
  final int count;

  const DayCount(this.day, this.count);
}

/// Kennzahlen des laufenden Jahres und Vergleich mit dem Vorjahr.
///
/// Das Vorjahr wird für den Vergleich nur bis zum gleichen Kalendertag gezählt,
/// damit ein laufendes Jahr nicht gegen ein vollständiges antritt.
class YearStatistics {
  final DateTime now;

  /// Datum des ältesten gespeicherten Einsatzes (ohne Filter). Davor hat die
  /// App keine Daten, was nicht mit „keine Einsätze“ verwechselt werden darf.
  final DateTime? dataStart;

  final List<Alarm> _alarms;

  YearStatistics(Iterable<Alarm> alarms, {required this.now, this.dataStart})
      : _alarms = alarms.where((a) => !a.date.isAfter(now)).toList();

  int get year => now.year;
  int get previousYear => now.year - 1;

  Iterable<Alarm> _inYear(int y) => _alarms.where((a) => a.date.year == y);

  late final int currentCount = _inYear(year).length;

  /// Einsätze des Vorjahres bis einschließlich des heutigen Kalendertags.
  late final int previousCountToDate = _inYear(previousYear)
      .where((a) => a.date.month < now.month || (a.date.month == now.month && a.date.day <= now.day))
      .length;

  /// Einsätze je Monat, Index 0 = Januar.
  List<int> monthlyCounts(int y) {
    final counts = List<int>.filled(12, 0);
    for (final a in _inYear(y)) {
      counts[a.date.month - 1]++;
    }
    return counts;
  }

  /// Gibt es überhaupt Daten aus dem Vorjahr?
  bool get hasPreviousYear => dataStart != null && dataStart!.year < year;

  /// Reicht die Historie bis in den Januar des Vorjahres zurück? Sonst ist der
  /// Vergleich nur eingeschränkt aussagekräftig.
  bool get previousYearComplete => dataStart != null && dataStart!.isBefore(DateTime(previousYear, 2));

  /// Veränderung zum gleichen Vorjahreszeitraum in Prozent, oder `null`, wenn
  /// die Historie dafür nicht reicht.
  int? get changePercent {
    if (!previousYearComplete || previousCountToDate == 0) return null;
    return ((currentCount - previousCountToDate) / previousCountToDate * 100).round();
  }

  /// Durchschnittliche Einsätze pro Monat im laufenden Jahr, gerechnet ab
  /// Jahresbeginn bzw. ab dem ersten gespeicherten Einsatz. `null`, solange
  /// weniger als ein Monat abgedeckt ist.
  double? get averagePerMonth {
    var from = DateTime(year);
    if (dataStart != null && dataStart!.isAfter(from)) from = dataStart!;
    final days = _calendarDaysBetween(from, now) + 1;
    if (days < 30) return null;
    return currentCount / (days / (365.25 / 12));
  }

  /// Kalendertage seit dem letzten Einsatz (0 = heute).
  int? get daysSinceLast {
    if (_alarms.isEmpty) return null;
    final last = _alarms.map((a) => a.date).reduce((a, b) => a.isAfter(b) ? a : b);
    return _calendarDaysBetween(last, now);
  }

  /// Tag mit den meisten Einsätzen im laufenden Jahr, bei Gleichstand der jüngste.
  DayCount? get busiestDay {
    final counts = <DateTime, int>{};
    for (final a in _inYear(year)) {
      final day = DateTime(a.date.year, a.date.month, a.date.day);
      counts[day] = (counts[day] ?? 0) + 1;
    }
    DayCount? best;
    counts.forEach((day, count) {
      final b = best;
      if (b == null || count > b.count || (count == b.count && day.isAfter(b.day))) best = DayCount(day, count);
    });
    return best;
  }

  /// Über UTC gerechnet, damit die Zeitumstellung keinen Tag verschluckt.
  static int _calendarDaysBetween(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
}
