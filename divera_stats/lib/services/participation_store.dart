import 'package:shared_preferences/shared_preferences.dart';

/// Merkt sich, welche Status der Nutzer als Zusage wertet.
class ParticipationStore {
  static const String prefKey = 'participation_status_ids';

  const ParticipationStore();

  /// `null`, solange noch nichts festgelegt wurde.
  Future<Set<int>?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(prefKey)?.map(int.tryParse).whereType<int>().toSet();
  }

  Future<void> write(Set<int> statusIds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(prefKey, [for (final id in statusIds) '$id']);
  }
}
