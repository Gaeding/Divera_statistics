import '../models/alarm_model.dart';
import 'keyword_category.dart';

/// Ein Kalendermonat als Schlüssel für Diagramme.
class YearMonth implements Comparable<YearMonth> {
  final int year;
  final int month;

  const YearMonth(this.year, this.month);

  factory YearMonth.of(DateTime d) => YearMonth(d.year, d.month);

  int get daysInMonth => DateTime(year, month + 1, 0).day;

  /// z. B. „09/26“
  String get shortLabel => '${month.toString().padLeft(2, '0')}/${(year % 100).toString().padLeft(2, '0')}';

  @override
  int compareTo(YearMonth other) => year != other.year ? year.compareTo(other.year) : month.compareTo(other.month);

  @override
  bool operator ==(Object other) => other is YearMonth && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);

  @override
  String toString() => shortLabel;
}

/// Reine Auswertungsfunktionen über eine (bereits gefilterte) Alarmliste.
class AlarmStatistics {
  final List<Alarm> alarms;
  final KeywordCatalog keywords;

  const AlarmStatistics(this.alarms, {this.keywords = KeywordCatalog.defaults});

  /// Anzahl je Status-ID.
  Map<int, int> countByStatus() {
    final counts = <int, int>{};
    for (final a in alarms) {
      counts[a.myStatusId] = (counts[a.myStatusId] ?? 0) + 1;
    }
    return counts;
  }

  /// Anzahl je Stichwort-Kategorie, in Katalog-Reihenfolge, nur Kategorien > 0.
  Map<KeywordCategory, int> countByCategory() {
    final counts = {for (final c in keywords.categories) c: 0, KeywordCategory.other: 0};
    for (final a in alarms) {
      final c = keywords.categoryOf(a.title);
      counts[c] = counts[c]! + 1;
    }
    counts.removeWhere((_, v) => v == 0);
    return counts;
  }

  /// Index 0 = Montag … 6 = Sonntag.
  List<int> countByWeekday() {
    final counts = List<int>.filled(7, 0);
    for (final a in alarms) {
      counts[a.date.weekday - 1]++;
    }
    return counts;
  }

  /// Index = Stunde 0 … 23 (Ortszeit).
  List<int> countByHour() {
    final counts = List<int>.filled(24, 0);
    for (final a in alarms) {
      counts[a.date.hour]++;
    }
    return counts;
  }

  /// Anzahl je Wochentag (Index 0 = Montag) und Zeitblock (Ortszeit).
  /// [blockHours] muss 24 teilen.
  List<List<int>> countByWeekdayAndTime({int blockHours = 2}) {
    final counts = List.generate(7, (_) => List<int>.filled(24 ~/ blockHours, 0));
    for (final a in alarms) {
      counts[a.date.weekday - 1][a.date.hour ~/ blockHours]++;
    }
    return counts;
  }

  /// Anzahl je Monat, chronologisch und lückenlos vom ersten bis zum letzten
  /// Monat mit Einsätzen. Monate dazwischen ohne Einsätze stehen mit 0 darin.
  Map<YearMonth, int> countByMonth() {
    final counts = <YearMonth, int>{};
    for (final a in alarms) {
      final key = YearMonth.of(a.date);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort();
    if (keys.isEmpty) return const {};
    final result = <YearMonth, int>{};
    for (var m = keys.first; m.compareTo(keys.last) <= 0; m = YearMonth.of(DateTime(m.year, m.month + 1))) {
      result[m] = counts[m] ?? 0;
    }
    return result;
  }

  /// Index 0 = Tag 1 des Monats.
  List<int> countByDayOfMonth(YearMonth month) {
    final counts = List<int>.filled(month.daysInMonth, 0);
    for (final a in alarms) {
      if (a.date.year == month.year && a.date.month == month.month) {
        counts[a.date.day - 1]++;
      }
    }
    return counts;
  }
}
