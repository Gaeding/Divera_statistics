import 'alarm_model.dart';

/// Eine Status-Definition der eigenen DIVERA-Einheit (z. B. „3 Min“).
///
/// Die IDs sind je Einheit unterschiedlich und werden deshalb aus der
/// API-Antwort (`data.cluster.status`) gelesen statt fest im Code zu stehen.
class StatusDefinition {
  final int id;
  final String name;

  /// Farbe als Hex-String ohne `#`, z. B. `"4CAF50"`. Kann leer sein.
  final String colorHex;
  final int sorting;

  /// Name der Einheit, zu der der Status gehört. Leer, wenn unbekannt.
  final String unit;

  const StatusDefinition({
    required this.id,
    required this.name,
    this.colorHex = '',
    this.sorting = 0,
    this.unit = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'colorHex': colorHex,
        'sorting': sorting,
        'unit': unit,
      };

  factory StatusDefinition.fromMap(Map<String, dynamic> map) {
    return StatusDefinition(
      id: map['id'] as int,
      name: (map['name'] as String?) ?? '',
      colorHex: (map['colorHex'] as String?) ?? '',
      sorting: (map['sorting'] as int?) ?? 0,
      unit: (map['unit'] as String?) ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StatusDefinition &&
      other.id == id &&
      other.name == name &&
      other.colorHex == colorHex &&
      other.sorting == sorting &&
      other.unit == unit;

  @override
  int get hashCode => Object.hash(id, name, colorHex, sorting, unit);

  @override
  String toString() => 'StatusDefinition($id, $name)';
}

/// Nachschlagewerk für Status-Labels und -Farben.
///
/// Unbekannte IDs (z. B. ein inzwischen gelöschter Status) bekommen ein
/// generisches Label, statt aus der Statistik zu verschwinden.
class StatusCatalog {
  static const String noResponseLabel = 'Keine Rückmeldung';
  static const String noResponseColorHex = '9E9E9E';
  static const String unknownColorHex = '607D8B';

  /// Status, die bis v1.1.0 fest im Code standen.
  ///
  /// Nur Rückfallebene: Einsätze aus alten Versionen oder deren Backups tragen
  /// diese IDs ohne Namen, bis der erste Abruf die Definitionen aus DIVERA
  /// liefert. Abgerufene Definitionen haben immer Vorrang.
  static const Map<int, StatusDefinition> _legacy = {
    72063: StatusDefinition(id: 72063, name: '3 Min', colorHex: '4CAF50'),
    72066: StatusDefinition(id: 72066, name: '8 Min', colorHex: 'FBC02D'),
    72067: StatusDefinition(id: 72067, name: '>8 Min', colorHex: 'FF9800'),
    72062: StatusDefinition(id: 72062, name: 'Nicht einsatzbereit', colorHex: 'F44336'),
    72061: StatusDefinition(id: 72061, name: 'Außer Dienst', colorHex: 'B71C1C'),
  };

  final Map<int, StatusDefinition> _byId;

  StatusCatalog(Iterable<StatusDefinition> definitions) : _byId = {for (final d in definitions) d.id: d};

  const StatusCatalog.empty() : _byId = const {};

  bool get isEmpty => _byId.isEmpty;

  StatusDefinition? operator [](int id) => _byId[id];

  String labelFor(int statusId) {
    if (statusId == Alarm.noResponseStatusId) return noResponseLabel;
    final name = (_byId[statusId] ?? _legacy[statusId])?.name ?? '';
    return name.isNotEmpty ? name : 'Status $statusId';
  }

  String colorHexFor(int statusId) {
    if (statusId == Alarm.noResponseStatusId) return noResponseColorHex;
    final hex = (_byId[statusId] ?? _legacy[statusId])?.colorHex ?? '';
    return hex.isNotEmpty ? hex : unknownColorHex;
  }

  /// Liefert alle relevanten Status-IDs in sinnvoller Reihenfolge:
  /// bekannte Definitionen nach `sorting`, danach unbekannte IDs aus den
  /// Daten und zuletzt „Keine Rückmeldung“.
  List<int> orderedIds(Iterable<int> idsInData) {
    final known = _byId.values.toList()
      ..sort((a, b) {
        final bySorting = a.sorting.compareTo(b.sorting);
        return bySorting != 0 ? bySorting : a.id.compareTo(b.id);
      });
    final result = <int>[for (final d in known) d.id];
    final unknown = idsInData.where((id) => id != Alarm.noResponseStatusId && !_byId.containsKey(id)).toSet().toList()
      ..sort();
    result.addAll(unknown);
    result.add(Alarm.noResponseStatusId);
    return result;
  }
}
