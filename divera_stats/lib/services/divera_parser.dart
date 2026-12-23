import '../models/alarm_model.dart';
import '../models/status_definition.dart';

/// Ergebnis eines Abrufs von `/api/v2/pull/all`.
class PullResult {
  final List<Alarm> alarms;
  final List<StatusDefinition> statuses;

  /// Name der Einheit, aus der die Daten stammen; leer, wenn DIVERA keinen liefert.
  final String unit;

  /// Anzahl der Alarm-Einträge, die wegen fehlender ID/Datum verworfen wurden.
  final int skippedAlarms;

  const PullResult({
    required this.alarms,
    required this.statuses,
    this.unit = '',
    this.skippedAlarms = 0,
  });
}

/// Wandelt die JSON-Antwort von `/api/v2/pull/all` in Modelle um.
///
/// Reine Funktion ohne I/O, damit sie mit Beispiel-Antworten getestet werden kann.
PullResult parsePullResponse(Object? decoded) {
  final data = _asMap(_asMap(decoded)?['data']);

  final cluster = _asMap(data?['cluster']);
  final unit = (cluster?['name'] ?? '').toString().trim();

  final alarms = <Alarm>[];
  var skipped = 0;
  final items = _asMap(_asMap(data?['alarm'])?['items']);
  if (items != null) {
    for (final value in items.values) {
      final map = _asMap(value);
      final alarm = map == null ? null : Alarm.fromDiveraJson(map);
      if (alarm == null) {
        skipped++;
      } else {
        alarms.add(alarm.copyWith(unit: unit));
      }
    }
  }
  alarms.sort((a, b) => b.date.compareTo(a.date));

  final statuses = <StatusDefinition>[];
  final statusMap = _asMap(cluster?['status']);
  final sorting = cluster?['statussorting'];
  final sortIndex = <int, int>{};
  if (sorting is List) {
    for (var i = 0; i < sorting.length; i++) {
      final id = int.tryParse(sorting[i].toString());
      if (id != null) sortIndex[id] = i;
    }
  }
  if (statusMap != null) {
    statusMap.forEach((key, value) {
      final map = _asMap(value);
      final id = int.tryParse((map?['id'] ?? key).toString());
      if (map == null || id == null || id <= 0) return;
      statuses.add(StatusDefinition(
        id: id,
        name: (map['name'] ?? '').toString(),
        colorHex: (map['color_hex'] ?? '').toString().replaceAll('#', ''),
        sorting: sortIndex[id] ?? int.tryParse('${map['sorting']}') ?? 999,
        unit: unit,
      ));
    });
  }

  return PullResult(alarms: alarms, statuses: statuses, unit: unit, skippedAlarms: skipped);
}

Map<String, dynamic>? _asMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((k, v) => MapEntry(k.toString(), v));
  return null;
}
