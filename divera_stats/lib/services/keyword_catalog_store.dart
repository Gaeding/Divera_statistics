import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../logic/keyword_category.dart';

/// Speichert die eigenen Stichwort-Kategorien.
class KeywordCatalogStore {
  static const String prefKey = 'keyword_categories';

  const KeywordCatalogStore();

  /// Liefert die Standardkategorien, solange nichts angepasst wurde.
  Future<KeywordCatalog> read() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(prefKey);
    if (stored == null) return KeywordCatalog.defaults;
    try {
      final list = jsonDecode(stored) as List;
      return KeywordCatalog(list.map(KeywordCategory.fromJson).whereType<KeywordCategory>().toList());
    } catch (_) {
      return KeywordCatalog.defaults;
    }
  }

  Future<void> write(KeywordCatalog catalog) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefKey, jsonEncode([for (final c in catalog.categories) c.toJson()]));
  }

  Future<void> reset() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(prefKey);
  }
}
