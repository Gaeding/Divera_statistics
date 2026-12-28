import 'package:flutter/material.dart';

/// Gemeinsames Aussehen aller Bildschirme.
ThemeData buildAppTheme(Brightness brightness) {
  return ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.red.shade700,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    ),
    // Weiß auf diesem Rot erreicht einen Kontrast von knapp 5:1.
    appBarTheme: AppBarTheme(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
  );
}

/// Farbe für Diagramme mit nur einer Datenreihe. Farbunterschiede bleiben so
/// den Diagrammen vorbehalten, in denen sie etwas bedeuten (Status, Kategorie, Jahr).
Color chartColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark ? Colors.red.shade400 : Colors.red.shade600;

/// Stil für erklärende Hilfstexte, in Hell und Dunkel gut lesbar.
TextStyle hintStyle(BuildContext context, {double fontSize = 12}) =>
    TextStyle(fontSize: fontSize, color: Theme.of(context).colorScheme.onSurfaceVariant);
