import 'package:flutter/material.dart';

import '../logic/keyword_category.dart';
import '../services/database_helper.dart';
import '../services/keyword_catalog_store.dart';
import '../ui/colors.dart';

/// Verwaltung der eigenen Stichwort-Kategorien für Filter und Diagramm.
class KeywordCategoriesScreen extends StatefulWidget {
  /// Für Tests: Stichworte statt aus der Datenbank direkt übergeben.
  final List<String>? titles;

  const KeywordCategoriesScreen({super.key, this.titles});

  @override
  State<KeywordCategoriesScreen> createState() => _KeywordCategoriesScreenState();
}

class _KeywordCategoriesScreenState extends State<KeywordCategoriesScreen> {
  static const _store = KeywordCatalogStore();

  KeywordCatalog? _catalog;
  List<String> _titles = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final catalog = await _store.read();
    final titles = widget.titles ?? (await DatabaseHelper.instance.getAllAlarms()).map((a) => a.title).toList();
    if (!mounted) return;
    setState(() {
      _catalog = catalog;
      _titles = titles;
    });
  }

  Future<void> _save(List<KeywordCategory> categories) async {
    final catalog = KeywordCatalog(categories);
    setState(() => _catalog = catalog);
    await _store.write(catalog);
  }

  Future<void> _delete(KeywordCatalog catalog, int index) async {
    await _save([...catalog.categories]..removeAt(index));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Kategorie ${catalog.categories[index].label} gelöscht.'),
        action: SnackBarAction(
          label: 'Rückgängig',
          onPressed: () {
            if (mounted) _save(catalog.categories);
          },
        ),
      ));
  }

  Future<void> _reset() async {
    await _store.reset();
    if (mounted) setState(() => _catalog = KeywordCatalog.defaults);
  }

  Future<void> _edit(KeywordCatalog catalog, [int? index]) async {
    final categories = [...catalog.categories];
    final result = await showDialog<KeywordCategory>(
      context: context,
      builder: (context) => _CategoryDialog(
        initial: index == null ? null : categories[index],
        colorIndex: catalog.nextColorIndex,
        takenLabels: {
          KeywordCategory.other.label.toLowerCase(),
          for (var i = 0; i < categories.length; i++)
            if (i != index) categories[i].label.toLowerCase(),
        },
      ),
    );
    if (result == null || !mounted) return;
    if (index == null) {
      categories.add(result);
    } else {
      categories[index] = result;
    }
    await _save(categories);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Stichwort-Kategorien'),
        actions: [
          IconButton(
            icon: const Icon(Icons.restore),
            tooltip: 'Standard wiederherstellen',
            onPressed: catalog == null ? null : _confirmReset,
          ),
        ],
      ),
      body: catalog == null ? const Center(child: CircularProgressIndicator()) : _buildList(catalog),
    );
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Standard wiederherstellen?'),
        content: const Text('Deine eigenen Kategorien werden durch BMA, FEU und TH ersetzt.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Wiederherstellen')),
        ],
      ),
    );
    if (ok == true) await _reset();
  }

  Widget _buildList(KeywordCatalog catalog) {
    final counts = <KeywordCategory, int>{};
    final unassigned = <String, int>{};
    for (final t in _titles) {
      final c = catalog.categoryOf(t);
      counts[c] = (counts[c] ?? 0) + 1;
      if (c == KeywordCategory.other) unassigned[t.trim()] = (unassigned[t.trim()] ?? 0) + 1;
    }
    final topUnassigned = unassigned.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final categories = catalog.categories;

    return ReorderableListView(
      padding: const EdgeInsets.all(16),
      buildDefaultDragHandles: false,
      header: const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: Text(
          'Passt ein Stichwort zu mehreren Kategorien, zählt die oberste. '
          'Die Reihenfolge änderst du durch Ziehen am rechten Rand.',
        ),
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: categories.length >= KeywordCatalog.maxCategories ? null : () => _edit(catalog),
            icon: const Icon(Icons.add),
            label: const Text('Kategorie hinzufügen'),
          ),
          if (categories.length >= KeywordCatalog.maxCategories)
            const Text('Mehr als ${KeywordCatalog.maxCategories} Kategorien sind im Diagramm nicht unterscheidbar.'),
          const SizedBox(height: 24),
          Text(
            'Sonstige (${counts[KeywordCategory.other] ?? 0})',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            topUnassigned.isEmpty
                ? 'Alle gespeicherten Einsätze sind einer Kategorie zugeordnet.'
                : 'Diese Stichworte sind noch keiner Kategorie zugeordnet:',
          ),
          for (final e in topUnassigned.take(10))
            Padding(padding: const EdgeInsets.only(top: 6), child: Text('• ${e.key} (${e.value})')),
          if (topUnassigned.length > 10)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('und ${topUnassigned.length - 10} weitere'),
            ),
        ],
      ),
      onReorder: (from, to) {
        final list = [...categories];
        final moved = list.removeAt(from);
        list.insert(to > from ? to - 1 : to, moved);
        _save(list);
      },
      children: [
        for (var i = 0; i < categories.length; i++)
          Card(
            key: ValueKey(categories[i].label),
            child: ListTile(
              leading: CircleAvatar(radius: 10, backgroundColor: keywordColor(categories[i])),
              title: Text('${categories[i].label} (${counts[categories[i]] ?? 0})'),
              subtitle: Text(categories[i].terms.join(', ')),
              onTap: () => _edit(catalog, i),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: '${categories[i].label} löschen',
                    onPressed: () => _delete(catalog, i),
                  ),
                  ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CategoryDialog extends StatefulWidget {
  final KeywordCategory? initial;
  final int colorIndex;
  final Set<String> takenLabels;

  const _CategoryDialog({this.initial, required this.colorIndex, required this.takenLabels});

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final _label = TextEditingController(text: widget.initial?.label);
  late final _terms = TextEditingController(text: widget.initial?.terms.join(', '));
  String? _labelError;
  String? _termsError;

  @override
  void dispose() {
    _label.dispose();
    _terms.dispose();
    super.dispose();
  }

  void _submit() {
    final label = _label.text.trim();
    final terms = KeywordCatalog.parseTerms(_terms.text);
    setState(() {
      _labelError = label.isEmpty
          ? 'Bitte einen Namen eingeben'
          : (widget.takenLabels.contains(label.toLowerCase()) ? 'Diesen Namen gibt es schon' : null);
      _termsError = terms.isEmpty ? 'Bitte mindestens ein Kürzel eingeben' : null;
    });
    if (_labelError != null || _termsError != null) return;
    Navigator.pop(
      context,
      KeywordCategory(label, terms, colorIndex: widget.initial?.colorIndex ?? widget.colorIndex),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.initial == null ? 'Neue Kategorie' : 'Kategorie bearbeiten'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _label,
              decoration: InputDecoration(labelText: 'Name', errorText: _labelError),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _terms,
              decoration: InputDecoration(
                labelText: 'Kürzel, mit Komma getrennt',
                helperText: 'TH erkennt „TH 1“ und „TH1“. Mit Stern reicht der Wortanfang: FEU* erkennt auch „Feuer“.',
                helperMaxLines: 4,
                errorText: _termsError,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        TextButton(onPressed: _submit, child: const Text('Speichern')),
      ],
    );
  }
}
