import 'package:divera_stats/models/alarm_model.dart';
import 'package:divera_stats/models/status_definition.dart';
import 'package:divera_stats/screens/stats_screen.dart';
import 'package:divera_stats/widgets/charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test_helpers.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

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
    alarm(id: 4, title: 'Übung', date: DateTime(2026, 3, 1), status: 88888),
  ];

  Future<void> pump(WidgetTester tester, {List<Alarm>? override, double width = 1080}) async {
    tester.view.physicalSize = Size(width, 4000);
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

  Future<void> openTab(WidgetTester tester, String name) async {
    await tester.tap(find.widgetWithText(Tab, name));
    await tester.pumpAndSettle();
  }

  Future<void> openFilter(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.filter_list));
    await tester.pumpAndSettle();
  }

  Future<void> closeFilter(WidgetTester tester) async {
    await tester.tap(find.textContaining(' anzeigen'));
    await tester.pumpAndSettle();
  }

  testWidgets('zählt alle Einsätze, auch mit unbekannter Status-ID', (tester) async {
    await pump(tester);
    expect(find.text('4 Einsätze ausgewertet'), findsOneWidget);
    await openTab(tester, 'Beteiligung');
    expect(find.text('Status 88888 (1)'), findsOneWidget);
    expect(find.text('3 Min (1)'), findsOneWidget);
    expect(find.text('Keine Rückmeldung (1)'), findsOneWidget);
  });

  testWidgets('Kennzahlen bleiben beim Wechsel des Zeitraums, folgen aber dem Status-Filter', (tester) async {
    await pump(tester);
    expect(find.text('Einsätze 2026'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
    expect(find.text('Vor 9 Tagen'), findsOneWidget);
    expect(find.textContaining('Für 2025 sind keine Einsätze gespeichert'), findsOneWidget);

    await openFilter(tester);
    await tester.tap(find.byKey(const ValueKey('status-501')));
    await tester.pumpAndSettle();
    expect(find.text('Vor 40 Tagen'), findsOneWidget);

    await tester.tap(find.text('Alle Einsätze'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Letzte 24 Stunden').last);
    await tester.pumpAndSettle();
    expect(find.text('Vor 40 Tagen'), findsOneWidget);
    expect(find.textContaining('unabhängig vom gewählten Zeitraum'), findsOneWidget);
  });

  testWidgets('eine Einheit: kein Einheiten-Filter', (tester) async {
    await pump(tester, override: [alarm(id: 1, unit: 'FF', date: DateTime(2026, 6, 1)), alarm(id: 2)]);
    await openFilter(tester);
    expect(find.text('Alle Einheiten'), findsNothing);
  });

  testWidgets('mehrere Einheiten lassen sich getrennt auswerten', (tester) async {
    await pump(tester, override: [
      alarm(id: 1, unit: 'FF', status: 501, date: DateTime(2026, 6, 1)),
      alarm(id: 2, unit: 'FF', status: 501, date: DateTime(2026, 6, 2)),
      alarm(id: 3, unit: 'THW', title: 'THV', status: 900, date: DateTime(2026, 5, 1)),
    ]);
    expect(find.text('3 Einsätze ausgewertet'), findsOneWidget);
    await openFilter(tester);
    await tester.tap(find.text('Alle Einheiten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('THW').last);
    await tester.pumpAndSettle();

    expect(find.text('1 Einsatz ausgewertet'), findsOneWidget);
    expect(find.text('Einheit: THW'), findsOneWidget);
    expect(find.text('Vor 40 Tagen'), findsOneWidget);
    expect(find.byKey(const ValueKey('status-900')), findsOneWidget);
    expect(find.byKey(const ValueKey('status-501')), findsNothing);
  });

  testWidgets('Beteiligung: Status festlegen, Quote berechnen und merken', (tester) async {
    await pump(tester);
    await openTab(tester, 'Beteiligung');
    expect(find.textContaining('Lege fest, welche Status'), findsOneWidget);
    await tester.tap(find.text('Status festlegen'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('attending-0')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('attending-501')));
    await tester.tap(find.byKey(const ValueKey('attending-502')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('50 %'), findsOneWidget);
    expect(find.text('Zugesagt bei 2 von 4 Einsätzen'), findsOneWidget);

    // Bleibt nach dem erneuten Öffnen und ignoriert den Status-Filter.
    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    await openTab(tester, 'Beteiligung');
    await openFilter(tester);
    await tester.tap(find.byKey(const ValueKey('status-0')));
    await tester.pumpAndSettle();
    expect(find.text('Zugesagt bei 2 von 4 Einsätzen'), findsOneWidget);
  });

  testWidgets('Jahresvergleich zeigt beide Jahre', (tester) async {
    await pump(tester, override: [
      ...alarms,
      alarm(id: 10, date: DateTime(2025, 1, 5)),
      alarm(id: 11, date: DateTime(2025, 6, 10, 23)),
      alarm(id: 12, date: DateTime(2025, 11, 1)),
    ]);
    expect(find.text('Jahresvergleich 2025 / 2026'), findsOneWidget);
    expect(find.text('Jeweils bis 10.06.: 4 Einsätze, im Vorjahr 2 (+100 %)'), findsOneWidget);
  });

  testWidgets('zeigt Hinweis zur Datenbasis', (tester) async {
    await pump(tester);
    expect(find.textContaining('seit 15.01.2026'), findsOneWidget);
    expect(find.textContaining('Ältester gespeicherter Einsatz: 01.03.2026'), findsOneWidget);
  });

  testWidgets('Status-Checkboxen kommen aus dem Katalog und filtern', (tester) async {
    await pump(tester);
    await openFilter(tester);

    for (final key in ['status-501', 'status-502', 'status-88888', 'status-0']) {
      expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
    }

    await tester.tap(find.byKey(const ValueKey('status-88888')));
    await tester.pumpAndSettle();
    expect(find.text('3 Einsätze ausgewertet'), findsOneWidget);
    expect(find.textContaining('Status (3/4)'), findsOneWidget);

    await tester.tap(find.text('Keine'));
    await tester.pumpAndSettle();
    expect(find.text('Keine Einsätze für die gewählte Filterkombination vorhanden.'), findsOneWidget);

    await tester.tap(find.text('Alle'));
    await tester.pumpAndSettle();
    expect(find.text('4 Einsätze ausgewertet'), findsOneWidget);
  });

  testWidgets('Tagesansicht: blättert durch Monate und schließt sich beim Filterwechsel', (tester) async {
    await pump(tester);
    final chart = find.byType(CountBarChart);
    final rect = tester.getRect(chart);
    // Dritter von vier Monaten (Mai), rechts neben der 28 breiten y-Achse
    await tester.tapAt(Offset(rect.left + 28 + (rect.width - 28) * 5 / 8, rect.bottom - 40));
    await tester.pumpAndSettle();
    expect(find.text('Einsätze im Monat 05/26'), findsOneWidget);
    await tester.tap(find.byTooltip('Vorheriger Monat'));
    await tester.pumpAndSettle();
    expect(find.text('Einsätze im Monat 04/26'), findsOneWidget);

    await openFilter(tester);
    await tester.tap(find.byKey(const ValueKey('status-0')));
    await tester.pumpAndSettle();
    await closeFilter(tester);
    expect(find.text('Einsätze nach Monaten'), findsOneWidget);

    await tester.tap(find.byTooltip('Filter zurücksetzen'));
    await tester.pumpAndSettle();
    expect(find.text('4 Einsätze ausgewertet'), findsOneWidget);
  });

  testWidgets('viele Monate: Beschriftungen überlappen nicht', (tester) async {
    await pump(tester,
        override: [
          for (var i = 0; i < 30; i++) alarm(id: i + 1, date: DateTime(2024, 1 + i, 1)),
        ],
        width: 400);
    final labels = find.textContaining(RegExp(r'^\d\d/\d\d$'));
    expect(labels, findsAtLeastNWidgets(3));
    final rects = labels.evaluate().map((e) => tester.getRect(find.byWidget(e.widget))).toList()
      ..sort((a, b) => a.left.compareTo(b.left));
    for (var i = 1; i < rects.length; i++) {
      // Die Testschrift ist breiter als Roboto (dort knapp 30), daher der Abstand der Mitten
      expect(rects[i].center.dx - rects[i - 1].center.dx, greaterThanOrEqualTo(40));
    }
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
