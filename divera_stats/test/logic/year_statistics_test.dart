import 'package:divera_stats/logic/year_statistics.dart';
import 'package:divera_stats/models/alarm_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_helpers.dart';

void main() {
  YearStatistics stats(List<DateTime> dates, DateTime now, {DateTime? dataStart}) {
    final List<Alarm> alarms = [for (final (i, d) in dates.indexed) alarm(id: i + 1, date: d)];
    final sorted = [...dates]..sort();
    return YearStatistics(alarms, now: now, dataStart: dataStart ?? (sorted.isEmpty ? null : sorted.first));
  }

  test('Vorjahr zählt nur bis zum gleichen Kalendertag', () {
    final s = stats([
      DateTime(2025, 1, 2),
      DateTime(2025, 6, 10, 23, 59), // zählt noch
      DateTime(2025, 6, 11), // zählt nicht mehr
      DateTime(2025, 12, 31),
      DateTime(2026, 1, 1),
      DateTime(2026, 6, 10, 8),
      DateTime(2026, 6, 9),
    ], DateTime(2026, 6, 10, 12));
    expect(s.currentCount, 3);
    expect(s.previousCountToDate, 2);
    expect(s.changePercent, 50);
    expect(s.monthlyCounts(2025), [1, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 1]);
  });

  test('unvollständiges Vorjahr liefert keine Prozentangabe', () {
    final s = stats([DateTime(2025, 3, 1), DateTime(2026, 4, 1)], DateTime(2026, 6, 10));
    expect(s.hasPreviousYear, isTrue);
    expect(s.previousYearComplete, isFalse);
    expect(s.changePercent, isNull);
  });

  test('Durchschnitt rechnet ab dem ersten gespeicherten Einsatz', () {
    final now = DateTime(2026, 12, 31, 12);
    expect(stats([for (var m = 1; m <= 12; m++) DateTime(2026, m, 1)], now).averagePerMonth, closeTo(1, 0.01));
    expect(stats([for (var m = 7; m <= 12; m++) DateTime(2026, m, 1)], now).averagePerMonth, closeTo(1, 0.02));
    expect(stats([DateTime(2026, 12, 20)], now).averagePerMonth, isNull);
  });

  test('Tage seit letztem Einsatz sind Kalendertage, auch über die Zeitumstellung', () {
    expect(stats([DateTime(2026, 6, 9, 23, 50)], DateTime(2026, 6, 10, 0, 10)).daysSinceLast, 1);
    expect(stats([DateTime(2026, 3, 28)], DateTime(2026, 3, 30)).daysSinceLast, 2);
    expect(stats([], DateTime(2026)).daysSinceLast, isNull);
  });

  test('stärkster Tag: laufendes Jahr, bei Gleichstand der jüngste', () {
    final s = stats([
      for (var i = 0; i < 5; i++) DateTime(2025, 8, 1, i),
      DateTime(2026, 2, 1, 3),
      DateTime(2026, 2, 1, 9),
      DateTime(2026, 5, 4, 1),
      DateTime(2026, 5, 4, 20),
    ], DateTime(2026, 6, 10));
    expect(s.busiestDay!.day, DateTime(2026, 5, 4));
    expect(s.busiestDay!.count, 2);
    expect(stats([DateTime(2025, 8, 1)], DateTime(2026, 1, 1)).busiestDay, isNull);
  });

  test('Einsätze in der Zukunft werden ignoriert', () {
    expect(stats([DateTime(2026, 7, 1)], DateTime(2026, 6, 10)).currentCount, 0);
  });
}
