import 'package:divera_stats/logic/keyword_category.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void expectCategory(String title, KeywordCategory expected) {
    expect(KeywordCategory.of(title), expected, reason: title);
  }

  test('erkennt FEU-Stichworte', () {
    expectCategory('FEU 2', KeywordCategory.feu);
    expectCategory('FEU2 Zimmerbrand', KeywordCategory.feu);
    expectCategory('feu klein', KeywordCategory.feu);
    expectCategory('B: FEU-Y', KeywordCategory.feu);
  });

  test('erkennt TH-Stichworte als eigenes Wort', () {
    expectCategory('TH 1', KeywordCategory.th);
    expectCategory('TH1', KeywordCategory.th);
    expectCategory('THL', KeywordCategory.th);
    expectCategory('TH-Wasser', KeywordCategory.th);
    expectCategory('th klein', KeywordCategory.th);
  });

  test('TH als Teil eines Wortes zählt nicht (früherer Fehler)', () {
    expectCategory('MITHILFE RD', KeywordCategory.other);
    expectCategory('Tragehilfe Rettungsdienst', KeywordCategory.other);
    expectCategory('Pathologie', KeywordCategory.other);
  });

  test('BMA hat Vorrang vor FEU', () {
    expectCategory('BMA', KeywordCategory.bma);
    expectCategory('FEU BMA', KeywordCategory.bma);
    expectCategory('FEU-BMA Schule', KeywordCategory.bma);
  });

  test('Sonstige', () {
    expectCategory('', KeywordCategory.other);
    expectCategory('Übung', KeywordCategory.other);
    expectCategory('Kein Stichwort', KeywordCategory.other);
  });
}
