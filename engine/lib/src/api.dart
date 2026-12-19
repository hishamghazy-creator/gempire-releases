/// The seam a page uses to read from the ERP.
///
/// The sync engine answers "what changed since my last pull"; a page needs the
/// other question - "give me this one page's body, for this person, right now".
/// Without a seam for it every page owner builds their own HTTP, and twelve
/// agents end up with twelve ideas of what a 401 means and where the session
/// cookie goes.
///
/// The shape is deliberately small and fakeable:
///
/// ```dart
/// final ApiResult result = await api.get('/internal/clients', query: {'status': 'active'});
/// switch (result.kind) {
///   case ApiResultKind.ok:          build(result.json);
///   case ApiResultKind.unauthorized: askToSignIn();
///   case ApiResultKind.notFound:    showMissing();
///   case ApiResultKind.locked:      showPinGate();
///   case ApiResultKind.offline:     showOffline();
///   case ApiResultKind.failed:      showError(result.message);
/// }
/// ```
///
/// Three rules this file holds:
///
/// * **No exceptions for expected outcomes.** A 401, a 404, a 500 and a dead
///   network are four different things a page must show differently, so they
///   are four kinds in one result, not four exceptions to catch.
/// * **Account-scoped.** The transport carries the session of the person who is
///   signed in; it never guesses a user id from a query parameter.
/// * **Lock-aware at the app layer.** The transport knows nothing about the
///   lock; `PageApi` in the app refuses to call when the app is locked, so a
///   timer behind the PIN gate cannot reach the server with the key still in
///   memory.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// One call. Built by a page, sent by the transport.
class ApiRequest {
  const ApiRequest({
    required this.method,
    required this.path,
    this.query = const {},
    this.body,
  });

  const ApiRequest.get(String path, {Map<String, String> query = const {}})
      : this(method: 'GET', path: path, query: query);

  const ApiRequest.post(String path, {Object? body, Map<String, String> query = const {}})
      : this(method: 'POST', path: path, query: query, body: body);

  /// The HTTP verb. The transport sends it as given: the API layer above
  /// already builds PATCH, PUT and DELETE requests, and a transport that
  /// silently refused them turned a working page into "failed (0)".
  final String method;

  /// Path from the API root, with a leading slash, for example
  /// `/internal/clients`. No host, no scheme: the transport owns the base URL.
  final String path;

  /// Query parameters. Values are strings; a page that has an int calls
  /// `toString()` so nothing here has to guess a serialisation.
  final Map<String, String> query;

  /// JSON body for POST. Null for GET.
  final Object? body;
}

/// What came back, in a form a page can switch on.
class ApiResult {
  const ApiResult._(this.kind, {this.status, this.json, this.message});

  /// The call landed and the body parsed.
  const ApiResult.ok(Object? json, {int status = 200}) : this._(ApiResultKind.ok, status: status, json: json);

  /// The session is gone or was never there. The page should send the person
  /// to sign-in; it must not retry.
  const ApiResult.unauthorized({String? message})
      : this._(ApiResultKind.unauthorized, status: 401, message: message);

  /// Signed in, but this record is not theirs to see, or is gone.
  const ApiResult.notFound({String? message})
      : this._(ApiResultKind.notFound, status: 404, message: message);

  /// The server answered and said no. `status` says how.
  const ApiResult.failed(int status, {String? message})
      : this._(ApiResultKind.failed, status: status, message: message);

  /// There is no line. Nothing was sent.
  const ApiResult.offline({String? message})
      : this._(ApiResultKind.offline, message: message);

  /// The app is behind the PIN. Nothing was sent, and nothing should be shown
  /// as if it had been.
  const ApiResult.locked() : this._(ApiResultKind.locked);

  final ApiResultKind kind;
  final int? status;
  final Object? json;
  final String? message;

  bool get ok => kind == ApiResultKind.ok;

  /// A body that is a JSON object, which is what every ERP endpoint returns.
  Map<String, dynamic>? get map => json is Map<String, dynamic> ? json as Map<String, dynamic> : null;

  /// A body that is a JSON array.
  List<dynamic>? get list => json is List ? json as List : null;

  @override
  String toString() => 'ApiResult(${kind.name}${status == null ? '' : ' $status'})';
}

enum ApiResultKind { ok, unauthorized, notFound, failed, offline, locked }

/// The thing a page owner injects. Implemented by [HttpApiTransport] in the
/// app and by a fake in a test.
abstract class ApiTransport {
  Future<ApiResult> send(ApiRequest request);
}

/// Talks to the ERP over HTTP with the session cookie the sign-in produced.
class HttpApiTransport implements ApiTransport {
  HttpApiTransport({
    required this.baseUrl,
    this.sessionToken,
    this.clientVersion,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client();

  final String baseUrl;

  /// The session cookie value from `/internal-auth/login`. Owned by whoever
  /// holds the credentials; this class only sends it.
  String? sessionToken;

  /// Which build is talking, as `desktop-<version>`. The server stores it and
  /// never refuses a call for it, so it is a courtesy that buys a fact: which
  /// builds are still out there.
  final String? clientVersion;

  final Duration timeout;
  final http.Client _client;

  Map<String, String> get _headers => {
        'accept': 'application/json',
        if (sessionToken != null) 'cookie': 'internal_session=$sessionToken',
        if (clientVersion != null && clientVersion!.isNotEmpty) 'x-client-version': clientVersion!,
      };

  @override
  Future<ApiResult> send(ApiRequest request) async {
    final uri = Uri.parse('$baseUrl${request.path}').replace(queryParameters: request.query.isEmpty ? null : request.query);
    try {
      final http.Response response;
      if (request.method == 'GET') {
        response = await _client.get(uri, headers: _headers).timeout(timeout);
      } else if (request.method == 'POST' && request.body != null) {
        response = await _client
            .post(uri, headers: {..._headers, 'content-type': 'application/json'}, body: jsonEncode(request.body))
            .timeout(timeout);
      } else if (const {'PATCH', 'PUT', 'DELETE'}.contains(request.method)) {
        // The three verbs the API layer above actually builds. An allowlist,
        // not "anything": a typo'd or invented verb still fails here, before
        // it reaches the network, the way it always has. This class used to
        // answer "Unsupported method" for everything but GET and POST, which
        // made PageApi.patch and PageApi.delete fail at runtime as failed(0) -
        // a network-shaped answer to a bug in here.
        final outbound = http.Request(request.method, uri)
          ..headers.addAll({
            ..._headers,
            if (request.body != null) 'content-type': 'application/json',
          })
          ..body = request.body == null ? '' : jsonEncode(request.body);
        response = await _client
            .send(outbound)
            .then(http.Response.fromStream)
            .timeout(timeout);
      } else {
        return ApiResult.failed(0, message: 'Unsupported method ${request.method}.');
      }
      return _interpret(response);
    } on TimeoutException {
      return const ApiResult.offline(message: 'The request timed out.');
    } on http.ClientException catch (e) {
      return ApiResult.offline(message: e.message);
    } on SocketException catch (e) {
      return ApiResult.offline(message: e.message);
    } on HttpException catch (e) {
      return ApiResult.offline(message: e.message);
    } on FormatException catch (e) {
      // A body that is not JSON is the server's problem, not the page's.
      return ApiResult.failed(502, message: 'The server sent something that is not JSON: ${e.message}');
    }
  }

  void close() => _client.close();

  ApiResult _interpret(http.Response response) {
    final status = response.statusCode;
    Object? decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = null;
      }
    }
    if (status >= 200 && status < 300) return ApiResult.ok(decoded, status: status);
    final message = decoded is Map && decoded['detail'] != null ? '${decoded['detail']}' : null;
    if (status == 401) return ApiResult.unauthorized(message: message);
    if (status == 404) return ApiResult.notFound(message: message);
    return ApiResult.failed(status, message: message);
  }
}
