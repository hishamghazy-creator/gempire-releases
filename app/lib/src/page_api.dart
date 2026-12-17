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

class PageApi {
  PageApi({required AppState app, required ApiTransport transport, bool Function()? isCurrent})
      : _app = app,
        _transport = transport,
        _isCurrent = isCurrent;

  /// For tests: always answers with the same canned result.
  PageApi.fake(ApiResult result)
      : _app = null,
        _transport = _FixedTransport(result),
        _isCurrent = null;

  final AppState? _app;
  final ApiTransport _transport;
  final bool Function()? _isCurrent;

  Future<ApiResult> get(String path, {Map<String, String> query = const {}}) =>
      _send(ApiRequest.get(path, query: query));

  Future<ApiResult> post(String path, {Object? body, Map<String, String> query = const {}}) =>
      _send(ApiRequest.post(path, body: body, query: query));

  Future<ApiResult> _send(ApiRequest request) async {
    final app = _app;
    if (_isCurrent?.call() == false) return const ApiResult.locked();
    if (app != null) {
      // Not signed in, or behind the PIN: nothing leaves the process.
      if (!app.signedIn || app.locked) return const ApiResult.locked();
    }
    final result = await _transport.send(request);
    return _isCurrent?.call() == false ? const ApiResult.locked() : result;
  }
}

class _FixedTransport implements ApiTransport {
  _FixedTransport(this._result);
  final ApiResult _result;
  @override
  Future<ApiResult> send(ApiRequest request) async => _result;
}
