import 'package:divera_stats/logic/keyword_category.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectCategory(String title, KeywordCategory expected) {
    expect(KeywordCatalog.defaults.categoryOf(title), expected, reason: title);
  }

  test('erkennt FEU-Stichworte', () {
    expectCategory('FEU 2', KeywordCategory.feu);
    expectCategory('FEU2 Zimmerbrand', KeywordCategory.feu);
    expectCategory('feu klein', KeywordCategory.feu);
    expectCategory('B: FEU-Y', KeywordCategory.feu);
  });

  test('erkennt TH-Stichworte am Wortanfang', () {
    expectCategory('TH 1', KeywordCategory.th);
    expectCategory('TH1', KeywordCategory.th);
    expectCategory('THL', KeywordCategory.th);
    expectCategory('TH-Wasser', KeywordCategory.th);
    expectCategory('th klein', KeywordCategory.th);
    // Zusammengeschriebene Stichworte aus echten Alarmen
    expectCategory('THGAS HAUS', KeywordCategory.th);
    expectCategory('THPDRZS', KeywordCategory.th);
  });

  test('TH mitten im Wort zählt nicht (früherer Fehler)', () {
    expectCategory('MITHILFE RD', KeywordCategory.other);
    expectCategory('Tragehilfe Rettungsdienst', KeywordCategory.other);
    expectCategory('Pathologie', KeywordCategory.other);
  });

  test('BMA hat Vorrang vor FEU', () {
    expectCategory('BMA', KeywordCategory.bma);
    expectCategory('FEU BMA', KeywordCategory.bma);
    expectCategory('FEU-BMA Schule', KeywordCategory.bma);
  });

  group('eigene Kategorien', () {
    const vu = KeywordCategory('Verkehrsunfall', ['VU P', 'VU'], colorIndex: 3);
    const brand = KeywordCategory('Brand', ['B', 'Brand*'], colorIndex: 4);
    const catalog = KeywordCatalog([vu, brand]);

    test('ganze Wörter mit angehängten Ziffern, Stern als Wortanfang', () {
      expect(catalog.categoryOf('B3 Wohnhaus'), brand);
      expect(catalog.categoryOf('b 2'), brand);
      expect(catalog.categoryOf('Brandmeldeanlage'), brand);
      expect(catalog.categoryOf('Baum auf Straße'), KeywordCategory.other);
      expect(catalog.categoryOf('BX'), KeywordCategory.other);
    });

    test('Kürzel aus mehreren Wörtern müssen am Stück vorkommen', () {
      const only = KeywordCatalog([
        KeywordCategory('P', ['VU P'], colorIndex: 0)
      ]);
      expect(only.categoryOf('H2 VU-P eingeklemmt').label, 'P');
      expect(only.categoryOf('VU mit P'), KeywordCategory.other);
    });

    test('die oberste passende Kategorie gewinnt', () {
      expect(catalog.categoryOf('VU mit Brand'), vu);
      expect(const KeywordCatalog([brand, vu]).categoryOf('VU mit Brand'), brand);
    });

    test('Kürzel einlesen und freie Farbe finden', () {
      expect(KeywordCatalog.parseTerms(' TH, ,THL ,*, VU P'), ['TH', 'THL', 'VU P']);
      expect(KeywordCatalog.defaults.nextColorIndex, 3);
    });
  });

  test('Sonstige', () {
    expectCategory('', KeywordCategory.other);
    expectCategory('Übung', KeywordCategory.other);
    expectCategory('Kein Stichwort', KeywordCategory.other);
  });
}
