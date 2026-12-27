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
    expect(catalog.labelFor(88888), 'Status 88888');
    expect(catalog.colorHexFor(88888), StatusCatalog.unknownColorHex);
    expect(catalog.colorHexFor(502), StatusCatalog.unknownColorHex);
  });

  test('Status aus Versionen bis 1.1.0 haben ohne Abruf ihre alten Namen, der Abruf hat Vorrang', () {
    const empty = StatusCatalog.empty();
    expect(empty.labelFor(72062), 'Nicht einsatzbereit');
    expect(empty.labelFor(72063), '3 Min');
    expect(empty.labelFor(72066), '8 Min');
    expect({
      for (final id in [72062, 72063, 72066]) empty.colorHexFor(id)
    }, hasLength(3));
    final synced = StatusCatalog(const [StatusDefinition(id: 72063, name: 'Komme', colorHex: '000000')]);
    expect(synced.labelFor(72063), 'Komme');
    expect(synced.colorHexFor(72063), '000000');
  });

  test('orderedIds: Definitionen nach Sortierung, dann Unbekannte, dann 0', () {
    expect(catalog.orderedIds([0, 999, 501, 123, 999]), [502, 501, 123, 999, 0]);
  });

  test('leerer Katalog funktioniert für alte Datenbestände', () {
    const empty = StatusCatalog.empty();
    expect(empty.isEmpty, isTrue);
    expect(empty.orderedIds([88888, 0]), [88888, 0]);
  });
}
