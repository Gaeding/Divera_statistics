import 'dart:io';

import 'package:divera_stats/services/sync_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 6, 10, 12);

  test('trim behält nur Einträge der letzten 72 Stunden', () {
    final lines = [
      SyncLog.formatEntry(now.subtract(const Duration(hours: 100)), 'alt', true),
      SyncLog.formatEntry(now.subtract(const Duration(hours: 10)), 'neu', true),
      'kaputte Zeile',
      '[kein-datum] x',
    ];
    final trimmed = SyncLog.trim(lines, now);
    expect(trimmed, hasLength(1));
    expect(trimmed.single, contains('[neu]'));
  });

  test('append kürzt die Datei, statt sie unbegrenzt wachsen zu lassen', () async {
    final dir = await Directory.systemTemp.createTemp('synclog');
    addTearDown(() => dir.delete(recursive: true));
    final log = SyncLog(directory: () async => dir);

    await log.append('alt', true, now: now.subtract(const Duration(days: 5)));
    await log.append('neu', false, detail: 'HTTP 500', now: now);

    final content = await File('${dir.path}/${SyncLog.fileName}').readAsLines();
    expect(content, hasLength(1));
    expect(content.single, contains('FEHLGESCHLAGEN – HTTP 500'));
    expect(await log.readRecent(now: now), content);
  });
}
