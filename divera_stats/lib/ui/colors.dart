import 'package:flutter/material.dart';

import '../logic/keyword_category.dart';
import '../models/status_definition.dart';

/// Wandelt einen Hex-String (`"4CAF50"`, `"#4CAF50"`, `"FF4CAF50"`) in eine Farbe um.
Color colorFromHex(String hex, {Color fallback = Colors.blueGrey}) {
  final clean = hex.replaceAll('#', '').trim();
  final value = int.tryParse(clean, radix: 16);
  if (value == null) return fallback;
  if (clean.length == 6) return Color(0xFF000000 | value);
  if (clean.length == 8) return Color(value);
  return fallback;
}

/// Schwarze oder weiße Schrift, je nachdem was auf [background] besser lesbar ist.
Color readableTextColor(Color background) => background.computeLuminance() > 0.45 ? Colors.black : Colors.white;

extension StatusCatalogColors on StatusCatalog {
  Color colorFor(int statusId) => colorFromHex(colorHexFor(statusId));
}

/// Farben der Stichwort-Kategorien, siehe [KeywordCategory.colorIndex].
const List<Color> _keywordPalette = [
  Colors.deepOrange,
  Colors.blue,
  Colors.purple,
  Colors.teal,
  Colors.amber,
  Colors.pink,
  Colors.lightGreen,
  Colors.brown,
];

Color keywordColor(KeywordCategory category) {
  final i = category.colorIndex;
  return i >= 0 && i < _keywordPalette.length ? _keywordPalette[i] : Colors.blueGrey;
}
