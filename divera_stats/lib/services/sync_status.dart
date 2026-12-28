import 'package:shared_preferences/shared_preferences.dart';

import 'sync_service.dart';

/// Ergebnis des letzten Abrufs, wie [SyncService] es gespeichert hat.
class SyncStatus {
  final DateTime? lastAttempt;
  final bool failed;

  /// Grund des letzten Fehlers; leer nach einem erfolgreichen Abruf.
  final String error;

  /// Letzter erfolgreicher Abruf. `null` auch dann, wenn er vor Version 1.3.0
  /// lag und deshalb nicht gespeichert wurde.
  final DateTime? lastSuccess;
  final String unit;

  const SyncStatus({this.lastAttempt, this.failed = false, this.error = '', this.lastSuccess, this.unit = ''});

  factory SyncStatus.read(SharedPreferences prefs) {
    DateTime? date(String key) => DateTime.tryParse(prefs.getString(key) ?? '');
    return SyncStatus(
      lastAttempt: date(SyncService.prefLastSyncTime),
      failed: prefs.getBool(SyncService.prefLastSyncSuccess) == false,
      error: prefs.getString(SyncService.prefLastSyncError) ?? '',
      lastSuccess: date(SyncService.prefLastSuccessTime),
      unit: prefs.getString(SyncService.prefLastSyncUnit) ?? '',
    );
  }

  /// Beim Zurückholen der App nur neu abrufen, wenn der letzte Versuch älter ist.
  static const Duration resumeInterval = Duration(minutes: 15);

  bool isStale(DateTime now) => lastAttempt == null || now.difference(lastAttempt!).abs() >= resumeInterval;
}
