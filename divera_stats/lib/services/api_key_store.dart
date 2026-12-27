import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Speichert den DIVERA-Accesskey im sicheren Speicher des Betriebssystems
/// (Android Keystore / iOS Keychain) statt im Klartext in SharedPreferences.
class ApiKeyStore {
  static const String storageKey = 'divera_access_key';

  /// Alter Schlüssel in SharedPreferences (bis v1.1.0).
  static const String legacyPrefsKey = 'divera_access_key';

  /// Standard wäre `unlocked`: Dann könnte der Hintergrund-Sync den Key bei
  /// gesperrtem iPhone nicht lesen. So ist er ab dem ersten Entsperren nach
  /// einem Neustart lesbar und wandert nicht auf andere Geräte.
  static const IOSOptions iosOptions = IOSOptions(
    accessibility: KeychainAccessibility.first_unlock_this_device,
  );

  final FlutterSecureStorage _storage;

  const ApiKeyStore([this._storage = const FlutterSecureStorage(iOptions: iosOptions)]);

  /// Liest den Key. Ein noch in SharedPreferences liegender Key wird dabei
  /// einmalig in den sicheren Speicher verschoben und dort gelöscht.
  Future<String> read() async {
    final stored = await _storage.read(key: storageKey);
    if (stored != null && stored.isNotEmpty) return stored;

    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(legacyPrefsKey) ?? '';
    if (legacy.isNotEmpty) {
      await _storage.write(key: storageKey, value: legacy);
      await prefs.remove(legacyPrefsKey);
    }
    return legacy;
  }

  Future<void> write(String key) => _storage.write(key: storageKey, value: key.trim());

  Future<void> delete() async {
    await _storage.delete(key: storageKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(legacyPrefsKey);
  }
}
