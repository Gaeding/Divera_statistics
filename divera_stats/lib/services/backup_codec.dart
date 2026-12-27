import 'dart:convert';

import '../models/alarm_model.dart';
import '../models/status_definition.dart';

/// Fehler beim Einlesen einer Backup-Datei.
class BackupFormatException implements Exception {
  final String message;
  const BackupFormatException(this.message);

  @override
  String toString() => message;
}

/// Kodiert und dekodiert Backup-Dateien.
///
/// Format v2 (ab App-Version 1.2.0):
/// ```json
/// {"format": "divera_stats_backup", "version": 2, "exportedAt": "...",
///  "alarms": [{"id": 1, "title": "FEU 2", "date": 1700000000000, "statusId": 0,
///              "unit": "Feuerwehr Musterstadt"}],
///  "statuses": [{"id": 501, "name": "3 Min", "colorHex": "4CAF50", "sorting": 0,
///                "unit": "Feuerwehr Musterstadt"}]}
/// ```
/// `unit` fehlt, wenn die Einheit unbekannt ist. `statuses` ist optional und
/// sorgt dafür, dass die Statusnamen auch vor dem ersten Abruf stimmen.
///
/// Exportiert werden nur Stichwort, Zeitpunkt, eigener Status und Einheit. Adresse und
/// Einsatztext bleiben auf dem Gerät, weil der Text oft Adressen, Namen oder
/// Patienteninformationen enthält.
///
/// Das alte Format (v1, eine reine Liste mit `date` in Millisekunden) wird
/// weiterhin gelesen.
class BackupCodec {
  static const String formatName = 'divera_stats_backup';
  static const int currentVersion = 2;

  static String encode(
    List<Alarm> alarms, {
    List<StatusDefinition> statuses = const [],
    DateTime? exportedAt,
  }) {
    return jsonEncode({
      'format': formatName,
      'version': currentVersion,
      'exportedAt': (exportedAt ?? DateTime.now()).toIso8601String(),
      'alarms': [
        for (final a in alarms)
          {
            'id': a.id,
            'title': a.title,
            'date': a.date.millisecondsSinceEpoch,
            'statusId': a.myStatusId,
            if (a.unit.isNotEmpty) 'unit': a.unit,
          },
      ],
      'statuses': [for (final s in statuses) s.toMap()],
    });
  }

  /// Liest ein Backup. Ungültige Einträge werden übersprungen.
  static List<Alarm> decode(String content) {
    final Object? decoded;
    try {
      decoded = jsonDecode(content);
    } on FormatException {
      throw const BackupFormatException('Die Datei ist kein gültiges JSON.');
    }

    final List<dynamic> entries;
    final String statusField;
    if (decoded is List) {
      entries = decoded; // Format v1
      statusField = 'ucr_self_status_id';
    } else if (decoded is Map && decoded['format'] == formatName && decoded['alarms'] is List) {
      final version = decoded['version'];
      if (version is! int || version > currentVersion) {
        throw const BackupFormatException('Das Backup stammt aus einer neueren App-Version.');
      }
      entries = decoded['alarms'] as List;
      statusField = 'statusId';
    } else {
      throw const BackupFormatException('Die Datei ist kein Divera-Stats-Backup.');
    }

    final alarms = <Alarm>[];
    for (final entry in entries) {
      if (entry is! Map) continue;
      final id = _toInt(entry['id']);
      final dateMs = _toInt(entry['date']);
      if (id <= 0 || dateMs <= 0) continue;
      alarms.add(Alarm(
        id: id,
        title: (entry['title'] ?? '').toString(),
        text: '',
        date: DateTime.fromMillisecondsSinceEpoch(dateMs),
        address: '',
        myStatusId: _toInt(entry[statusField]),
        unit: (entry['unit'] ?? '').toString(),
      ));
    }
    return alarms;
  }

  /// Liest die Status-Definitionen eines Backups. Leer bei älteren Backups.
  static List<StatusDefinition> decodeStatuses(String content) {
    final Object? decoded;
    try {
      decoded = jsonDecode(content);
    } on FormatException {
      return const [];
    }
    final entries = decoded is Map ? decoded['statuses'] : null;
    if (entries is! List) return const [];
    return [
      for (final e in entries)
        if (e is Map && _toInt(e['id']) > 0)
          StatusDefinition(
            id: _toInt(e['id']),
            name: (e['name'] ?? '').toString(),
            colorHex: (e['colorHex'] ?? '').toString(),
            sorting: _toInt(e['sorting']),
            unit: (e['unit'] ?? '').toString(),
          ),
    ];
  }

  static int _toInt(Object? v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }
}
