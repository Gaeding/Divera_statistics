import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/api_key_store.dart';

/// Fragt den API-Key ab und speichert ihn. Liefert `true`, wenn gespeichert wurde.
///
/// Ein bereits hinterlegter Key wird nicht angezeigt, sondern nur ersetzt.
Future<bool> showApiKeyDialog(BuildContext context) async =>
    await showDialog<bool>(context: context, builder: (context) => const _ApiKeyDialog()) ?? false;

class _ApiKeyDialog extends StatefulWidget {
  const _ApiKeyDialog();

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
    if (!mounted) return;
    setState(() {
      if (text.isNotEmpty) _controller.text = text;
      _error = text.isEmpty ? 'Die Zwischenablage ist leer' : null;
    });
  }

  Future<void> _save() async {
    if (_controller.text.trim().isEmpty) {
      setState(() => _error = 'Bitte den API-Key einfügen');
      return;
    }
    try {
      await const ApiKeyStore().write(_controller.text);
    } catch (e) {
      if (mounted) setState(() => _error = 'Speichern fehlgeschlagen: $e');
      return;
    }
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('API-Key eintragen'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Der Key wird verschlüsselt auf diesem Gerät gespeichert.'),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autocorrect: false,
              enableSuggestions: false,
              onSubmitted: (_) => _save(),
              decoration: InputDecoration(
                labelText: 'API-Key',
                border: const OutlineInputBorder(),
                errorText: _error,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste),
                  tooltip: 'Aus Zwischenablage einfügen',
                  onPressed: _paste,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: _save, child: const Text('Speichern')),
      ],
    );
  }
}
