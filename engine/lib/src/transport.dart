/// The HTTP transport for the ERP sync protocol, and the seam the engine is
/// tested through.
///
/// `SyncTransport` is deliberately tiny: four calls. Everything the engine
/// does -- the outbox, the merge outcomes, the visibility sweep -- is decided
/// above it, so a test can put a fake in its place, or point the real one at
/// a dead port to make the app genuinely offline.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class SyncCallException implements Exception {
  SyncCallException(this.message);
  final String message;
  @override
  String toString() => 'SyncCallException: $message';
}

class SyncAuthException implements Exception {
  SyncAuthException(this.statusCode, this.body);
  final int statusCode;
  final String body;
  @override
  String toString() => 'SyncAuthException($statusCode): $body';
}

abstract class SyncTransport {
  /// True when the server answers at all. Never throws: being offline is a
  /// normal state, not an error.
  Future<bool> ping();

  Future<Capabilities> capabilities();

  Future<ChangePage> changes({
    required String entityType,
    String? cursor,
    int limit = 100,
  });

  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops);

  /// A direct call for the few actions that must be online and are never
  /// queued: the attendance punch. Not part of the sync protocol, and it
  /// throws when there is no line rather than pretending to have landed.
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    throw SyncCallException('this transport cannot make direct calls');
  }
}

/// Talks to a real ERP API. Keeps the session cookie the server issued at
/// sign-in and sends it on every call; the caller owns where that cookie
/// lives at rest (on Windows: DPAPI/Credential Manager, never the database).
class HttpSyncTransport implements SyncTransport {
  HttpSyncTransport({required this.baseUrl, this.sessionToken, this.clientVersion});

  final String baseUrl;
  String? sessionToken;

  /// `desktop-1.3.137+3`, `android-1.4.0+123`, `web-1.3.147`: one token saying
  /// which build is talking. The server keeps one row per person and overwrites
  /// it, and a missing or malformed value is stored as "unknown" rather than
  /// refused - so this can never break a call, and it is how a behaviour change
  /// waits until no old build is left.
  final String? clientVersion;
  final http.Client _client = http.Client();

  Map<String, String> get _headers => {
        'accept': 'application/json',
        if (sessionToken != null) 'cookie': 'internal_session=$sessionToken',
        if (clientVersion != null && clientVersion!.isNotEmpty) 'x-client-version': clientVersion!,
      };

  /// Signs in and keeps the session token. Returns the session body.
  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await _client.post(
      Uri.parse('$baseUrl/internal-auth/login'),
      headers: {'content-type': 'application/json', 'accept': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (response.statusCode != 200) {
      throw SyncAuthException(response.statusCode, response.body);
    }
    final cookies = response.headers['set-cookie'];
    if (cookies != null) {
      // Split on the cookie's own delimiters only. A `Set-Cookie` value can
      // carry a comma inside `Expires=Wed, 21 Oct 2026 ...`, so splitting the
      // header on commas can cut the session token in half and leave the app
      // signed out with no error to show.
      final match = RegExp(r'(?:^|[;,])\s*internal_session=([^;,\s]+)').firstMatch(cookies);
      if (match != null) {
        sessionToken = match.group(1);
      }
    }
    final body = jsonDecode(response.body);
    if (body is! Map) {
      throw SyncCallException('the sign-in answer was not the shape this build understands');
    }
    return body.cast<String, dynamic>();
  }

  @override
  Future<bool> ping() async {
    try {
      final response = await _client
          .get(Uri.parse('$baseUrl/health'), headers: _headers)
          .timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } on Exception {
      return false;
    }
  }

  @override
  Future<Capabilities> capabilities() async {
    final response = await _client.get(Uri.parse('$baseUrl/sync/capabilities'), headers: _headers);
    _ensureOk(response);
    return Capabilities.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  @override
  Future<ChangePage> changes({
    required String entityType,
    String? cursor,
    int limit = 100,
  }) async {
    final query = {
      'entity_type': entityType,
      'limit': '$limit',
      if (cursor != null) 'cursor': cursor,
    };
    final uri = Uri.parse('$baseUrl/sync/changes').replace(queryParameters: query);
    final response = await _client.get(uri, headers: _headers);
    _ensureOk(response);
    return ChangePage.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  @override
  Future<List<MutationOutcome>> mutate(List<OutboxOp> ops) async {
    if (ops.isEmpty) return const [];
    final response = await _client.post(
      Uri.parse('$baseUrl/sync/mutations'),
      headers: {..._headers, 'content-type': 'application/json'},
      body: jsonEncode({'operations': ops.map((o) => o.toJson()).toList()}),
    );
    _ensureOk(response);
    final decoded = jsonDecode(response.body);
    // Anything other than the list of answers is a failure this engine can
    // read: throwing here keeps the writes queued instead of letting a shape
    // surprise escape as an Error the push loop cannot catch.
    if (decoded is! List) {
      throw SyncCallException('the mutation answer was not a list of outcomes');
    }
    return [
      for (final item in decoded)
        if (item is Map) MutationOutcome.fromJson(item.cast<String, dynamic>()),
    ];
  }

  @override
  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final response = await _client.post(
      Uri.parse('$baseUrl$path'),
      headers: {..._headers, 'content-type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 8));
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw SyncAuthException(response.statusCode, response.body);
    }
    if (response.statusCode >= 300) {
      // The server's refusal is the answer; the screen shows it.
      throw SyncCallException('${response.statusCode} ${response.body}');
    }
    return (jsonDecode(response.body) as Map).cast<String, dynamic>();
  }

  void _ensureOk(http.Response response) {
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw SyncAuthException(response.statusCode, response.body);
    }
    if (response.statusCode != 200) {
      throw SyncCallException('sync call failed: ${response.statusCode} ${response.body}');
    }
  }

  /// Drops the underlying connection pool. The session token is kept in the
  /// caller's secure storage, not here.
  void close() => _client.close();
}
