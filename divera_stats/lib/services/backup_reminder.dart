import 'package:shared_preferences/shared_preferences.dart';

import '../models/alarm_model.dart';
import 'sync_service.dart';

/// Entscheidet, ob an ein Backup erinnert wird, und merkt sich das letzte.
///
/// DIVERA liefert archivierte Einsätze nicht erneut. Ohne Backup ist die
/// Historie bei Handywechsel oder Neuinstallation verloren.
class BackupReminder {
  static const String prefLastBackup = 'last_backup_time';
  static const String prefSnoozedUntil = 'backup_reminder_snoozed_until';
  static const String prefEnabled = 'backup_reminder_enabled';

  /// Abstand zwischen zwei Erinnerungen, wenn neue Einsätze dazugekommen sind.
  static const Duration interval = Duration(days: 30);

  /// Schonfrist nach dem ersten Abruf, bevor an das erste Backup erinnert wird.
  static const Duration firstBackupAfter = Duration(days: 7);
  static const Duration snoozeFor = Duration(days: 7);

  final SharedPreferences _prefs;

  const BackupReminder(this._prefs);

  static Future<BackupReminder> load() async => BackupReminder(await SharedPreferences.getInstance());

  bool get enabled => _prefs.getBool(prefEnabled) ?? true;
  Future<void> setEnabled(bool value) => _prefs.setBool(prefEnabled, value);

  DateTime? get lastBackup => _date(prefLastBackup);

  Future<void> recordBackup(DateTime now) async {
    await _prefs.setString(prefLastBackup, now.toIso8601String());
    await _prefs.remove(prefSnoozedUntil);
  }

  Future<void> snooze(DateTime now) => _prefs.setString(prefSnoozedUntil, now.add(snoozeFor).toIso8601String());

  bool isDue(Iterable<Alarm> alarms, DateTime now) {
    if (!enabled || alarms.isEmpty) return false;
    final snoozedUntil = _date(prefSnoozedUntil);
    if (snoozedUntil != null && now.isBefore(snoozedUntil)) return false;

    final last = lastBackup;
    if (last == null) {
      final firstSync = _date(SyncService.prefFirstSyncTime);
      return firstSync != null && now.difference(firstSync) >= firstBackupAfter;
    }
    return now.difference(last) >= interval && alarms.any((a) => a.date.isAfter(last));
  }

  DateTime? _date(String key) => DateTime.tryParse(_prefs.getString(key) ?? '');
}
