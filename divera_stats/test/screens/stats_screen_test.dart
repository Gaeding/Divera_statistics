import 'package:divera_stats/models/alarm_model.dart';
import 'package:divera_stats/models/status_definition.dart';
import 'package:divera_stats/screens/stats_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test_helpers.dart';

void main() {
  final now = DateTime(2026, 6, 10, 12);
  final catalog = StatusCatalog(const [
    StatusDefinition(id: 501, name: '3 Min', colorHex: '4CAF50', sorting: 0),
    StatusDefinition(id: 502, name: '8 Min', colorHex: 'FBC02D', sorting: 1),
  ]);
  final alarms = [
    alarm(id: 1, title: 'FEU 2', date: DateTime(2026, 6, 1), status: 501),
    alarm(id: 2, title: 'TH 1', date: DateTime(2026, 5, 1), status: 502),
    alarm(id: 3, title: 'BMA', date: DateTime(2026, 4, 1), status: 0),
    // Status-ID, die nicht im Katalog steht (z. B. andere Einheit/alter Status)
    alarm(id: 4, title: 'Übung', date: DateTime(2026, 3, 1), status: 72063),
  ];

  Future<void> pump(WidgetTester tester, {List<Alarm>? override}) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: StatsScreen(
        alarms: override ?? alarms,
        statusCatalog: catalog,
        syncedSince: DateTime(2026, 1, 15),
        now: now,
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('zählt alle Einsätze, auch mit unbekannter Status-ID', (tester) async {
    await pump(tester);
    expect(find.text('Filter anpassen (4 Einsätze)'), findsOneWidget);
    expect(find.text('Status 72063 (1)'), findsOneWidget);
    expect(find.text('3 Min (1)'), findsOneWidget);
    expect(find.text('Keine Rückmeldung (1)'), findsOneWidget);
  });

  testWidgets('zeigt Hinweis zur Datenbasis', (tester) async {
    await pump(tester);
    expect(find.textContaining('seit 15.01.2026'), findsOneWidget);
  });

  testWidgets('Status-Checkboxen kommen aus dem Katalog und filtern', (tester) async {
    await pump(tester);
    await tester.tap(find.textContaining('Filter anpassen'));
    await tester.pumpAndSettle();

    for (final key in ['status-501', 'status-502', 'status-72063', 'status-0']) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }

    await tester.tap(find.byKey(const ValueKey('status-72063')));
    await tester.pumpAndSettle();
    expect(find.text('Filter anpassen (3 Einsätze)'), findsOneWidget);
    expect(find.textContaining('Status (3/4)'), findsOneWidget);

    await tester.tap(find.text('Keine'));
    await tester.pumpAndSettle();
    expect(find.text('Keine Einsätze für die gewählte Filterkombination vorhanden.'), findsOneWidget);

    await tester.tap(find.text('Alle'));
    await tester.pumpAndSettle();
    expect(find.text('Filter anpassen (4 Einsätze)'), findsOneWidget);
  });

  testWidgets('Stichwort-Diagramm nutzt dieselbe Einordnung wie der Filter', (tester) async {
    await pump(tester);
    expect(find.text('FEU (1)'), findsOneWidget);
    expect(find.text('TH (1)'), findsOneWidget);
    expect(find.text('BMA (1)'), findsOneWidget);
    expect(find.text('Sonstige (1)'), findsOneWidget);
  });

  testWidgets('leere Datenbasis zeigt Hinweis statt Diagramme', (tester) async {
    await pump(tester, override: const []);
    expect(find.text('Keine Einsätze für die gewählte Filterkombination vorhanden.'), findsOneWidget);
  });
}
