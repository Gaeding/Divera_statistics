/// Eine Kategorie für Einsatzstichworte, z. B. „FEU“ mit den Kürzeln `FEU*`.
class KeywordCategory {
  static const KeywordCategory bma = KeywordCategory('BMA', ['BMA*'], colorIndex: 2);
  static const KeywordCategory feu = KeywordCategory('FEU', ['FEU*'], colorIndex: 0);
  static const KeywordCategory th = KeywordCategory('TH', ['TH', 'THL'], colorIndex: 1);

  /// Auffangkategorie für alles, was keine andere Kategorie erfasst.
  static const KeywordCategory other = KeywordCategory('Sonstige', [], colorIndex: -1);

  final String label;

  /// Kürzel, siehe [KeywordCatalog.categoryOf].
  final List<String> terms;

  /// Fester Platz in der Farbpalette, damit eine Kategorie beim Umsortieren
  /// oder Löschen anderer ihre Farbe behält.
  final int colorIndex;

  const KeywordCategory(this.label, this.terms, {required this.colorIndex});

  Map<String, dynamic> toJson() => {'label': label, 'terms': terms, 'color': colorIndex};

  static KeywordCategory? fromJson(Object? json) {
    if (json is! Map) return null;
    final label = json['label'];
    final terms = json['terms'];
    final color = json['color'];
    if (label is! String || label.isEmpty || terms is! List || color is! int) return null;
    return KeywordCategory(label, [for (final t in terms) t.toString()], colorIndex: color);
  }

  /// Der Name ist innerhalb eines Katalogs eindeutig.
  @override
  bool operator ==(Object other) => other is KeywordCategory && other.label == label;

  @override
  int get hashCode => label.hashCode;

  @override
  String toString() => 'KeywordCategory($label, $terms)';
}

/// Geordnete Liste der Kategorien. Filter und Diagramm verwenden dieselbe
/// Zuordnung und zählen deshalb gleich.
class KeywordCatalog {
  static const KeywordCatalog defaults = KeywordCatalog([KeywordCategory.bma, KeywordCategory.feu, KeywordCategory.th]);

  /// So viele Farben gibt es, die sich im Diagramm noch unterscheiden lassen.
  static const int maxCategories = 8;

  static final RegExp _separator = RegExp(r'[^A-Z0-9ÄÖÜß]+');
  static final RegExp _digits = RegExp(r'^\d*$');

  final List<KeywordCategory> categories;

  const KeywordCatalog(this.categories);

  /// Ordnet ein Stichwort zu; passen mehrere Kategorien, gewinnt die oberste.
  ///
  /// Verglichen werden ganze Wörter ohne Groß-/Kleinschreibung. Angehängte
  /// Ziffern zählen mit: `TH` erkennt „TH 1“, „TH1“ und „TH-Wasser“, aber nicht
  /// „MITHILFE“. Mit `*` am Ende reicht der Wortanfang: `FEU*` erkennt auch
  /// „Feuer“. Kürzel aus mehreren Wörtern („VU P“) müssen am Stück vorkommen.
  KeywordCategory categoryOf(String title) {
    final words = _words(title);
    for (final c in categories) {
      if (c.terms.any((t) => _matches(t, words))) return c;
    }
    return KeywordCategory.other;
  }

  int get nextColorIndex {
    final used = categories.map((c) => c.colorIndex).toSet();
    return [for (var i = 0; i < maxCategories; i++) i].firstWhere((i) => !used.contains(i), orElse: () => 0);
  }

  /// Zerlegt eine Eingabe wie „TH, THL“ in einzelne Kürzel ohne Leereinträge.
  static List<String> parseTerms(String input) =>
      input.split(',').map((t) => t.trim()).where((t) => _words(t).isNotEmpty).toList();

  static List<String> _words(String s) => s.toUpperCase().split(_separator).where((w) => w.isNotEmpty).toList();

  static bool _matches(String term, List<String> words) {
    final prefix = term.trim().endsWith('*');
    final parts = _words(term);
    if (parts.isEmpty) return false;
    for (var start = 0; start + parts.length <= words.length; start++) {
      var ok = true;
      for (var i = 0; i < parts.length && ok; i++) {
        final word = words[start + i];
        final part = parts[i];
        final isLast = i == parts.length - 1;
        ok = word == part ||
            (isLast && word.startsWith(part) && (prefix || _digits.hasMatch(word.substring(part.length))));
      }
      if (ok) return true;
    }
    return false;
  }
}
