import 'dart:io';

import 'package:divera_stats/screens/home_screen.dart';
import 'package:divera_stats/screens/setup_guide_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
    tempDir = await Directory.systemTemp.createTemp('setup_guide_test');
    await databaseFactory.setDatabasesPath(tempDir.path);
    PackageInfo.setMockInitialValues(
      appName: 'Divera Stats',
      packageName: 'test',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  /// Lässt echte Datenbankzugriffe durchlaufen und beendet dann Animationen.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> startApp(WidgetTester tester) async {
    // Die Testschrift ist deutlich breiter als Roboto, daher eine breite Fläche.
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: HomeScreen(key: UniqueKey())));
    await settle(tester);
  }

  testWidgets('erster Start zeigt die Anleitung, der zweite nicht mehr', (tester) async {
    await startApp(tester);
    expect(find.byType(SetupGuideScreen), findsOneWidget);

    await tester.pageBack();
    await settle(tester);
    expect(find.byType(SetupGuideScreen), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await startApp(tester);
    expect(find.byType(SetupGuideScreen), findsNothing);

    // Ohne Key bleibt sie auf der Hauptseite erreichbar.
    await tester.tap(find.text('Einrichtungsanleitung öffnen'));
    await settle(tester);
    expect(find.byType(SetupGuideScreen), findsOneWidget);
  });

  testWidgets('führt zur Key-Eingabe und ist in den Einstellungen abrufbar', (tester) async {
    await startApp(tester);
    await tester.tap(find.text('API-Key eintragen'));
    await settle(tester);
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await settle(tester);

    await tester.tap(find.byTooltip('Einstellungen'));
    await settle(tester);

    await tester.tap(find.text('Einrichtungsanleitung'));
    await settle(tester);
    expect(find.byType(SetupGuideScreen), findsOneWidget);
  });

  testWidgets('erklärt, wo der API-Key erstellt wird', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SetupGuideScreen()));
    expect(find.textContaining('Reiter „Login“'), findsOneWidget);
    expect(find.textContaining('„Mehr Einstellungen öffnen“'), findsOneWidget);
    expect(find.textContaining('+ API-Key'), findsOneWidget);
  });

  testWidgets('erklärt den Wechsel der Stammeinheit', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SetupGuideScreen()));
    final hint = find.textContaining('Einstellungen › Mitgliedschaften › Stammeinheit wechseln');
    await tester.scrollUntilVisible(hint, 200);
    expect(hint, findsOneWidget);
  });

  test('bereits eingerichtete App zeigt die Anleitung nicht ungefragt', () async {
    expect(await SetupGuideScreen.claimFirstStart(hasApiKey: true), isFalse);
    expect(await SetupGuideScreen.claimFirstStart(hasApiKey: false), isFalse);
  });
}
