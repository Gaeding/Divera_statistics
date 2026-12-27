import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'backup_codec.dart';
import 'backup_reminder.dart';
import 'database_helper.dart';

/// Ergebnis eines Backup-Imports.
class ImportResult {
  final int read;
  final int added;
  const ImportResult({required this.read, required this.added});
}

/// Datei- und Teilen-Logik rund um [BackupCodec].
class BackupHelper {
  /// Exportiert alle Alarme ohne Adresse und Einsatztext und öffnet den
  /// Teilen-Dialog. Die Datei liegt im temporären Verzeichnis der App.
  ///
  /// Liefert `false`, wenn der Teilen-Dialog abgebrochen wurde. Nur ein
  /// tatsächlich geteiltes Backup zählt für die Erinnerung.
  static Future<bool> export() async {
    final alarms = await DatabaseHelper.instance.getAllAlarms();
    final statuses = await DatabaseHelper.instance.getStatuses();
    final directory = await getTemporaryDirectory();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final file = File('${directory.path}/divera_stats_backup_$timestamp.json');
    await file.writeAsString(BackupCodec.encode(alarms, statuses: statuses));
    final result = await Share.shareXFiles(
      [XFile(file.path)],
      text: 'Divera Stats Backup (ohne Adressen und Einsatztexte)',
    );
    if (result.status == ShareResultStatus.dismissed) return false;
    await (await BackupReminder.load()).recordBackup(DateTime.now());
    return true;
  }

  /// Liest eine Backup-Datei ein. Gibt `null` zurück, wenn keine Datei gewählt wurde.
  /// Vorhandene lokale Einsätze werden nicht überschrieben.
  static Future<ImportResult?> import() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    final path = result?.files.single.path;
    if (path == null) return null;

    final content = await File(path).readAsString();
    final alarms = BackupCodec.decode(content);
    final added = await DatabaseHelper.instance.insertAlarmsIfAbsent(alarms);
    await DatabaseHelper.instance.insertStatusesIfAbsent(BackupCodec.decodeStatuses(content));
    return ImportResult(read: alarms.length, added: added);
  }
}
