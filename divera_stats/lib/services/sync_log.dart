import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Aktivitätsprotokoll der Synchronisation (`app_activity.log`).
///
/// Die Datei wird bei jedem Schreiben auf [retention] gekürzt, damit sie nicht
/// unbegrenzt wächst.
class SyncLog {
  static const Duration retention = Duration(hours: 72);
  static const String fileName = 'app_activity.log';

  final Future<Directory> Function() _directory;

  SyncLog({Future<Directory> Function()? directory}) : _directory = directory ?? getApplicationDocumentsDirectory;

  Future<File> get _file async => File('${(await _directory()).path}/$fileName');

  static String formatEntry(DateTime time, String source, bool success, [String? detail]) {
    final status = success ? 'ERFOLGREICH' : 'FEHLGESCHLAGEN';
    final suffix = (detail == null || detail.isEmpty) ? '' : ' – $detail';
    return '[${time.toIso8601String()}] [$source] Datenabruf $status$suffix';
  }

  /// Behält nur Zeilen, deren Zeitstempel jünger als [retention] ist.
  static List<String> trim(Iterable<String> lines, DateTime now) {
    final cutoff = now.subtract(retention);
    return lines.where((line) {
      if (!line.startsWith('[')) return false;
      final end = line.indexOf(']');
      if (end == -1) return false;
      final time = DateTime.tryParse(line.substring(1, end));
      return time != null && time.isAfter(cutoff);
    }).toList();
  }

  Future<void> append(String source, bool success, {String? detail, DateTime? now}) async {
    final time = now ?? DateTime.now();
    try {
      final file = await _file;
      final existing = await file.exists() ? await file.readAsLines() : <String>[];
      final lines = trim(existing, time)..add(formatEntry(time, source, success, detail));
      await file.writeAsString('${lines.join('\n')}\n');
    } catch (_) {
      // Logging darf die Synchronisation nie abbrechen.
    }
  }

  Future<List<String>> readRecent({DateTime? now}) async {
    final file = await _file;
    if (!await file.exists()) return const [];
    return trim(await file.readAsLines(), now ?? DateTime.now());
  }
}
