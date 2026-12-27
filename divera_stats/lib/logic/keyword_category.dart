/// Grobe Einordnung eines Einsatzstichworts.
enum KeywordCategory {
  feu('FEU'),
  th('TH'),
  bma('BMA'),
  other('Sonstige');

  final String label;
  const KeywordCategory(this.label);

  static final RegExp _separator = RegExp(r'[^A-Z0-9ÄÖÜ]+');
  static final RegExp _thToken = RegExp(r'^THL?\d*$');

  /// Ordnet ein Stichwort einer Kategorie zu.
  ///
  /// Geprüft werden einzelne Wörter, nicht Teilstrings: „TH 1“, „THL“ und
  /// „TH-Wasser“ zählen als TH, „MITHILFE“ aber nicht. Enthält ein Stichwort
  /// mehrere Kategorien (z. B. „FEU BMA“), gewinnt BMA vor FEU vor TH.
  /// Filter und Diagramm verwenden beide diese Funktion und zählen deshalb gleich.
  static KeywordCategory of(String title) {
    final tokens = title.toUpperCase().split(_separator).where((t) => t.isNotEmpty).toList();
    if (tokens.any((t) => t.startsWith('BMA'))) return bma;
    if (tokens.any((t) => t.startsWith('FEU'))) return feu;
    if (tokens.any(_thToken.hasMatch)) return th;
    return other;
  }
}
