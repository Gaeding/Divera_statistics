import 'dart:convert';

import 'package:http/http.dart' as http;

import 'divera_parser.dart';

/// Fehler beim Abruf der DIVERA API.
class DiveraApiException implements Exception {
  final String message;
  final int? statusCode;

  const DiveraApiException(this.message, {this.statusCode});

  @override
  String toString() => statusCode == null ? message : '$message (HTTP $statusCode)';
}

/// Kommunikation mit der DIVERA 24/7 REST-API.
///
/// Der HTTP-Client ist injizierbar, damit der Service ohne Netzwerk getestet
/// werden kann.
class DiveraService {
  static final Uri defaultBaseUri = Uri.parse('https://www.divera247.com');

  final String accessKey;
  final http.Client _client;
  final Uri baseUri;
  final Duration timeout;

  DiveraService({
    required this.accessKey,
    http.Client? client,
    Uri? baseUri,
    this.timeout = const Duration(seconds: 30),
  })  : _client = client ?? http.Client(),
        baseUri = baseUri ?? defaultBaseUri;

  /// Ruft `/api/v2/pull/all` ab.
  ///
  /// Hinweis: Diese Methode liefert laut DIVERA nur nicht archivierte Alarme.
  /// Die lokale Historie entsteht deshalb nur durch regelmäßige Synchronisation.
  ///
  /// [onRawBody] erhält die unverarbeitete Antwort (nur für den Debug-Modus).
  Future<PullResult> fetchPull({void Function(String body)? onRawBody}) async {
    // DIVERA erwartet den Key als Query-Parameter. Die URL wird deshalb
    // nirgends geloggt oder in Fehlermeldungen ausgegeben.
    final url = baseUri.replace(
      path: '/api/v2/pull/all',
      queryParameters: {'accesskey': accessKey},
    );

    final http.Response response;
    try {
      response = await _client.get(url).timeout(timeout);
    } catch (e) {
      throw DiveraApiException('Keine Verbindung zu DIVERA: ${e.runtimeType}');
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      throw DiveraApiException('API-Key ungültig oder abgelaufen', statusCode: response.statusCode);
    }
    if (response.statusCode != 200) {
      throw DiveraApiException('Unerwartete Antwort', statusCode: response.statusCode);
    }

    onRawBody?.call(response.body);

    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const DiveraApiException('Antwort ist kein gültiges JSON');
    }
    if (decoded is Map && decoded['success'] == false) {
      throw const DiveraApiException('DIVERA meldet einen Fehler (success=false)');
    }
    return parsePullResponse(decoded);
  }
}
