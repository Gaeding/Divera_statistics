import 'package:divera_stats/screens/keyword_categories_screen.dart';
import 'package:divera_stats/services/keyword_catalog_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(
      home: KeywordCategoriesScreen(titles: ['FEU 2', 'VU 1', 'VU 1', 'Übung']),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('neue Kategorie ordnet Stichworte sofort zu und wird gespeichert', (tester) async {
    await pump(tester);
    expect(find.text('Sonstige (3)'), findsOneWidget);
    expect(find.text('• VU 1 (2)'), findsOneWidget);

    await tester.tap(find.text('Kategorie hinzufügen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Unfall');
    await tester.enterText(find.byType(TextField).last, 'VU');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();

    expect(find.text('Unfall (2)'), findsOneWidget);
    expect(find.text('Sonstige (1)'), findsOneWidget);
    final stored = await const KeywordCatalogStore().read();
    expect(stored.categories.map((c) => c.label), ['BMA', 'FEU', 'TH', 'Unfall']);
    expect(stored.categories.last.colorIndex, 3);
  });

  testWidgets('lehnt doppelte Namen und leere Kürzel ab', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Kategorie hinzufügen'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'feu');
    await tester.tap(find.text('Speichern'));
    await tester.pumpAndSettle();
    expect(find.text('Diesen Namen gibt es schon'), findsOneWidget);
    expect(find.text('Bitte mindestens ein Kürzel eingeben'), findsOneWidget);
  });

  testWidgets('löschen und Standard wiederherstellen', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('FEU löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Sonstige (4)'), findsOneWidget);
    await tester.tap(find.text('Rückgängig'));
    await tester.pumpAndSettle();
    expect(find.text('FEU (1)'), findsOneWidget);
    await tester.tap(find.byTooltip('FEU löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Standard wiederherstellen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wiederherstellen'));
    await tester.pumpAndSettle();
    expect(find.text('FEU (1)'), findsOneWidget);
  });
}
