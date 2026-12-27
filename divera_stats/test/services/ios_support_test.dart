import 'dart:io';
import 'dart:ui';

import 'package:divera_stats/main.dart';
import 'package:divera_stats/services/api_key_store.dart';
import 'package:divera_stats/services/backup_helper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Accesskey ist für den Hintergrund-Sync auch bei gesperrtem iPhone lesbar', () {
    expect(ApiKeyStore.iosOptions.toMap()['accessibility'], 'first_unlock_this_device');
  });

  test('Teilen-Dialog bekommt eine nicht leere Fläche innerhalb des Bildschirms', () {
    const screen = Size(820, 1180);
    final origin = BackupHelper.shareOrigin(screen);
    expect(origin.isEmpty, isFalse);
    expect((Offset.zero & screen).contains(origin.topLeft), isTrue);
    expect((Offset.zero & screen).contains(origin.bottomRight), isTrue);
  });

  test('Name des Hintergrund-Tasks stimmt in Dart, Info.plist und AppDelegate überein', () {
    expect(
      File('ios/Runner/Info.plist').readAsStringSync(),
      contains('<string>$periodicSyncTaskName</string>'),
    );
    expect(
      File('ios/Runner/AppDelegate.swift').readAsStringSync(),
      contains('withIdentifier: "$periodicSyncTaskName"'),
    );
  });
}
