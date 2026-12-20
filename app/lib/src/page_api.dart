/// The app's side of the page seam: the same [ApiTransport] every page uses,
/// with the two rules that only the app knows about.
///
/// * **Locked means silent.** Behind the PIN gate there is no session in reach
///   and no reason to talk to the server; a call returns [ApiResult.locked]
///   without touching the network, so a page cannot show data it should not.
/// * **One transport, one session.** The session cookie comes from the signed-in
///   account, so a page never passes a user id and can never ask for someone
///   else's rows by getting the parameter wrong.
///
/// A page takes a [PageApi] in its constructor and a test hands it
/// [PageApi.fake], so no page test needs a network or an AppState.
library;

import 'package:gempire_sync/gempire_sync.dart';

import 'app_state.dart';
import 'offline_bodies.dart';

class PageApi {
  PageApi({
    required AppState app,
    required ApiTransport transport,
    OfflineBodies? offline,
    bool Function()? isCurrent,
  })  : _app = app,
        _transport = transport,
        _offline = offline,
        _isCurrent = isCurrent;

  /// A seam with no AppState: a test that proves what a page draws with no
  /// line passes a transport that is a dead socket, and the local file behind
  /// it. Nothing about the lock check changes for the app's own construction.
  PageApi.withTransport({
    required ApiTransport transport,
    OfflineBodies? offline,
    bool Function()? isCurrent,
  })  : _app = null,
        _transport = transport,
        _offline = offline,
        _isCurrent = isCurrent;

  /// For tests: always answers with the same canned result.
  PageApi.fake(ApiResult result)
      : _app = null,
        _transport = _FixedTransport(result),
        _offline = null,
        _isCurrent = null;

  final AppState? _app;
  final ApiTransport _transport;

  /// What this PC can answer from its own file when the line is dead. Null in
  /// a test that only cares about the network answer.
  final OfflineBodies? _offline;
  final bool Function()? _isCurrent;

  Future<ApiResult> get(String path, {Map<String, String> query = const {}}) =>
      _send(ApiRequest.get(path, query: query));

  Future<ApiResult> post(String path, {Object? body, Map<String, String> query = const {}}) =>
      _send(ApiRequest.post(path, body: body, query: query));

  /// PUT, for a call the server defines as a whole-record update with no
  /// partial form: the account's own username
  /// (PUT /internal-auth/username) is the one this build needs. Same shape as
  /// [patch]: the engine's transport carries the verb and the body.
  Future<ApiResult> put(String path, {Object? body, Map<String, String> query = const {}}) =>
      _send(ApiRequest(method: 'PUT', path: path, body: body, query: query));

  /// PATCH, for a write that updates an existing row rather than creating one:
  /// naming the performer of a stage the card already carries (the board's
  /// PATCH /workflow-stage-instances/{id}), and the ERP staff API's save edit
  /// (the web's PATCH /internal/clients/{id}). The transport carries the verb;
  /// this seam only has to stop hiding it (2026-12-19). It is built from the
  /// public [ApiRequest] constructor rather than a new factory in the engine,
  /// because the engine's transport belongs to the offline owner and already
  /// sends any method with its real body.
  Future<ApiResult> patch(String path, {Object? body, Map<String, String> query = const {}}) =>
      _send(ApiRequest(method: 'PATCH', path: path, body: body, query: query));

  /// A permanent delete - the web's DELETE. It is deliberately not queued by
  /// the sync outbox: a delete replayed later can land against a record that
  /// has changed since, so when there is no line the call is refused and the
  /// screen says nothing was sent.
  Future<ApiResult> delete(String path, {Map<String, String> query = const {}}) =>
      _send(ApiRequest(method: 'DELETE', path: path, query: query));
  Future<ApiResult> _send(ApiRequest request) async {
    final app = _app;
    if (_isCurrent?.call() == false) return const ApiResult.locked();
    if (app != null) {
      // Not signed in, or behind the PIN: nothing leaves the process.
      if (!app.signedIn || app.locked) return const ApiResult.locked();
    }
    final result = await _transport.send(request);
    // The network is asked first and always wins when it answers: a page never
    // shows yesterday's copy while the server is reachable. Only a dead line
    // falls through to the file this PC keeps.
    final local = result.kind == ApiResultKind.offline ? _offline?.answer(request) : null;
    return _isCurrent?.call() == false ? const ApiResult.locked() : (local ?? result);
  }
}

class _FixedTransport implements ApiTransport {
  _FixedTransport(this._result);
  final ApiResult _result;
  @override
  Future<ApiResult> send(ApiRequest request) async => _result;
}
