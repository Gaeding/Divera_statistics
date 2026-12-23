import '../models/alarm_model.dart';
import 'alarm_statistics.dart';

/// Anteil der Einsätze mit einem Status, den der Nutzer als Zusage gewertet hat.
class Participation {
  final int attended;
  final int total;

  const Participation(this.attended, this.total);

  factory Participation.of(Iterable<Alarm> alarms, Set<int> attendingStatusIds) {
    return Participation(alarms.where((a) => attendingStatusIds.contains(a.myStatusId)).length, alarms.length);
  }

  int get percent => total == 0 ? 0 : (attended / total * 100).round();

  /// Je Monat mit Einsätzen, chronologisch. Monate ohne Einsätze haben keine
  /// Quote und fehlen deshalb, statt fälschlich als 0 % zu erscheinen.
  static Map<YearMonth, Participation> byMonth(Iterable<Alarm> alarms, Set<int> attendingStatusIds, {int? last}) {
    final groups = <YearMonth, List<Alarm>>{};
    for (final a in alarms) {
      groups.putIfAbsent(YearMonth.of(a.date), () => []).add(a);
    }
    var months = groups.keys.toList()..sort();
    if (last != null && months.length > last) months = months.sublist(months.length - last);
    return {for (final m in months) m: Participation.of(groups[m]!, attendingStatusIds)};
  }
}
