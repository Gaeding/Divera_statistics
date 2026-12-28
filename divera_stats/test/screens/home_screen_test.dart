import 'dart:io';

import 'package:divera_stats/main.dart';
import 'package:divera_stats/screens/home_screen.dart';
import 'package:divera_stats/screens/settings_screen.dart';
import 'package:divera_stats/services/api_key_store.dart';
import 'package:divera_stats/services/database_helper.dart';
import 'package:divera_stats/services/sync_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../test_helpers.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    final dir = await Directory.systemTemp.createTemp('home_screen_test');
    await databaseFactory.setDatabasesPath(dir.path);
    final now = DateTime.now();
    await DatabaseHelper.instance.insertAlarms([
      alarm(id: 1, title: 'FEU 2', date: now.subtract(const Duration(days: 1)), text: 'Rauch'),
      alarm(id: 2, title: 'TH 1', date: now.subtract(const Duration(days: 2))),
      alarm(id: 3, title: 'BMA', date: now.subtract(const Duration(days: 300))),
    ]);
  });

  void setStorage({Map<String, Object> prefs = const {}, String key = ''}) {
    SharedPreferences.setMockInitialValues({'setup_guide_seen': true, ...prefs});
    FlutterSecureStorage.setMockInitialValues({if (key.isNotEmpty) ApiKeyStore.storageKey: key});
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MyApp(home: home));
    await settle(tester);
  }

  testWidgets('Zeitraum über der Liste filtert und wird gemerkt', (tester) async {
    setStorage();
    await start(tester, const HomeScreen());
    expect(find.text('2 Einsätze'), findsOneWidget);
    await tester.tap(find.text('1 Jahr'));
    await settle(tester);
    expect(find.text('3 Einsätze'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString('home_timeframe'), 'year');
  });

  testWidgets('nur Einsätze mit Text lassen sich aufklappen', (tester) async {
    setStorage();
    await start(tester, const HomeScreen());
    expect(find.byType(ExpansionTile), findsOneWidget);
    await tester.tap(find.text('FEU 2'));
    await settle(tester);
    expect(find.text('Rauch'), findsOneWidget);
  });

  testWidgets('fehlgeschlagener Abruf bleibt auf der Hauptseite sichtbar', (tester) async {
    // Im Test antwortet jede HTTP-Anfrage mit Status 400.
    setStorage(key: 'k', prefs: {SyncService.prefLastSuccessTime: '2026-12-01T10:00:00'});
    await start(tester, const HomeScreen());
    expect(find.text('Letzter Abruf fehlgeschlagen'), findsOneWidget);
    expect(find.textContaining('Zuletzt erfolgreich: Di, 01.12.2026, 10:00 Uhr'), findsOneWidget);
    expect(find.text('Erneut versuchen'), findsOneWidget);
  });

  testWidgets('Rückkehr in die App übernimmt neue Einsätze', (tester) async {
    setStorage();
    await start(tester, const HomeScreen());
    expect(find.text('2 Einsätze'), findsOneWidget);
    await tester.runAsync(() => DatabaseHelper.instance.insertAlarms([alarm(id: 4, date: DateTime.now())]));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(find.text('3 Einsätze'), findsOneWidget);
    await tester.runAsync(() => DatabaseHelper.instance.deleteAlarm(4));
  });

  testWidgets('Einstellungen: Design wählen, Key löschen nur nach Rückfrage', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'Divera Stats',
      packageName: 'test',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    addTearDown(() => themeNotifier.value = ThemeMode.system);
    setStorage(key: 'geheim');
    await start(tester, SettingsScreen(isDebugMode: false, onDebugModeChanged: (_) {}));
    expect(find.textContaining('geheim'), findsNothing);
    expect(find.textContaining('Build 112'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    await tester.tap(find.text('Dunkel'));
    await settle(tester);
    expect(prefs.getBool('is_dark_mode'), isTrue);
    await tester.tap(find.text('System'));
    await settle(tester);
    expect(prefs.containsKey('is_dark_mode'), isFalse);

    await tester.tap(find.byTooltip('API-Key löschen'));
    await settle(tester);
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);
    expect(await const ApiKeyStore().read(), 'geheim');
    await tester.tap(find.byTooltip('API-Key löschen'));
    await settle(tester);
    await tester.tap(find.text('Löschen'));
    await settle(tester);
    expect(await const ApiKeyStore().read(), isEmpty);
  });
}
