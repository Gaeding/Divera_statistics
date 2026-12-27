import 'package:divera_stats/services/backup_reminder.dart';
import 'package:divera_stats/services/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_helpers.dart';

void main() {
  final now = DateTime(2026, 6, 30, 12);
  DateTime daysAgo(int d) => now.subtract(Duration(days: d));
  final alarms = [alarm(date: daysAgo(3))];

  Future<BackupReminder> reminder({int? backup, int? firstSync}) {
    SharedPreferences.setMockInitialValues({
      if (backup != null) BackupReminder.prefLastBackup: daysAgo(backup).toIso8601String(),
      if (firstSync != null) SyncService.prefFirstSyncTime: daysAgo(firstSync).toIso8601String(),
    });
    return BackupReminder.load();
  }

  test('erstes Backup erst nach einer Woche Nutzung', () async {
    expect((await reminder()).isDue(alarms, now), isFalse);
    expect((await reminder(firstSync: 6)).isDue(alarms, now), isFalse);
    expect((await reminder(firstSync: 7)).isDue(alarms, now), isTrue);
    expect((await reminder(firstSync: 7)).isDue([], now), isFalse);
  });

  test('danach alle 30 Tage, aber nur mit neuen Einsätzen', () async {
    expect((await reminder(backup: 29)).isDue(alarms, now), isFalse);
    expect((await reminder(backup: 30)).isDue(alarms, now), isTrue);
    expect((await reminder(backup: 30)).isDue([alarm(date: daysAgo(40))], now), isFalse);
  });

  test('„Später“ verschiebt um eine Woche, ein Backup setzt zurück', () async {
    final r = await reminder(firstSync: 100);
    await r.snooze(now);
    expect(r.isDue(alarms, now.add(const Duration(days: 6))), isFalse);
    expect(r.isDue(alarms, now.add(const Duration(days: 7))), isTrue);
    await r.recordBackup(now);
    expect(r.lastBackup, now);
    expect(r.isDue(alarms, now.add(const Duration(days: 8))), isFalse);
  });

  test('lässt sich abschalten', () async {
    final r = await reminder(firstSync: 100);
    await r.setEnabled(false);
    expect(r.isDue(alarms, now), isFalse);
  });
}
