import 'package:divera_stats/models/status_definition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final catalog = StatusCatalog(const [
    StatusDefinition(id: 501, name: '3 Min', colorHex: '4CAF50', sorting: 1),
    StatusDefinition(id: 502, name: '8 Min', colorHex: '', sorting: 0),
  ]);

  test('liefert Namen und Farben aus den Definitionen', () {
    expect(catalog.labelFor(501), '3 Min');
    expect(catalog.colorHexFor(501), '4CAF50');
  });

  test('„Keine Rückmeldung“ für Status 0', () {
    expect(catalog.labelFor(0), StatusCatalog.noResponseLabel);
    expect(catalog.colorHexFor(0), StatusCatalog.noResponseColorHex);
  });

  test('unbekannte IDs bekommen ein generisches Label statt zu verschwinden', () {
    expect(catalog.labelFor(72063), 'Status 72063');
    expect(catalog.colorHexFor(72063), StatusCatalog.unknownColorHex);
    expect(catalog.colorHexFor(502), StatusCatalog.unknownColorHex);
  });

  test('orderedIds: Definitionen nach Sortierung, dann Unbekannte, dann 0', () {
    expect(catalog.orderedIds([0, 999, 501, 123, 999]), [502, 501, 123, 999, 0]);
  });

  test('leerer Katalog funktioniert für alte Datenbestände', () {
    const empty = StatusCatalog.empty();
    expect(empty.isEmpty, isTrue);
    expect(empty.orderedIds([72063, 0]), [72063, 0]);
  });
}
