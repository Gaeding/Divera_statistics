import 'package:divera_stats/logic/alarm_statistics.dart';
import 'package:divera_stats/logic/keyword_category.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_helpers.dart';

void main() {
  final stats = AlarmStatistics([
    alarm(id: 1, title: 'FEU 2', date: DateTime(2025, 12, 29, 23, 15), status: 501), // Montag
    alarm(id: 2, title: 'BMA', date: DateTime(2026, 1, 3, 2, 0), status: 501), // Samstag
    alarm(id: 3, title: 'TH 1', date: DateTime(2026, 1, 3, 23, 59), status: 0), // Samstag
    alarm(id: 4, title: 'Übung', date: DateTime(2026, 1, 31, 0, 0), status: 72063), // Samstag
  ]);

  test('countByStatus', () {
    expect(stats.countByStatus(), {501: 2, 0: 1, 72063: 1});
  });

  test('countByCategory', () {
    expect(stats.countByCategory(), {
      KeywordCategory.feu: 1,
      KeywordCategory.th: 1,
      KeywordCategory.bma: 1,
      KeywordCategory.other: 1,
    });
    expect(const AlarmStatistics([]).countByCategory(), isEmpty);
  });

  test('countByWeekday (Mo = 0)', () {
    expect(stats.countByWeekday(), [1, 0, 0, 0, 0, 3, 0]);
  });

  test('countByHour', () {
    final hours = stats.countByHour();
    expect(hours[23], 2);
    expect(hours[2], 1);
    expect(hours[0], 1);
    expect(hours.reduce((a, b) => a + b), 4);
  });

  test('countByMonth ist über den Jahreswechsel chronologisch sortiert', () {
    // Früher wurde nach „MM/yy“ als Text sortiert: 01/26 stand vor 12/25.
    final months = stats.countByMonth();
    expect(months.keys.map((m) => m.shortLabel), ['12/25', '01/26']);
    expect(months.values, [1, 3]);
  });

  test('countByDayOfMonth', () {
    final days = stats.countByDayOfMonth(const YearMonth(2026, 1));
    expect(days, hasLength(31));
    expect(days[2], 2);
    expect(days[30], 1);
    expect(const YearMonth(2028, 2).daysInMonth, 29);
  });
}
