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

Color keywordColor(KeywordCategory category) {
  switch (category) {
    case KeywordCategory.feu:
      return Colors.deepOrange;
    case KeywordCategory.th:
      return Colors.blue;
    case KeywordCategory.bma:
      return Colors.purple;
    case KeywordCategory.other:
      return Colors.blueGrey;
  }
}
