/// The page seam: what a page sees for each thing that can happen.
///
/// These are the four outcomes a page must not confuse: not signed in, gone,
/// the server saying no, and no line. Each has a different thing to show a
/// person, so each is its own kind rather than one exception.
library;

import 'package:test/test.dart';
import 'package:gempire_sync/gempire_sync.dart';

class _FakeTransport implements ApiTransport {
  _FakeTransport(this.result);
  final ApiResult result;
  ApiRequest? last;

  @override
  Future<ApiResult> send(ApiRequest request) async {
    last = request;
    return result;
  }
}

void main() {
  test('a page gets the body and the status when the call lands', () {
    const result = ApiResult.ok({'items': []}, status: 200);
    expect(result.ok, isTrue);
    expect(result.map, isNotNull);
    expect(result.list, isNull);
  });

  test('the four failures are told apart', () {
    expect(const ApiResult.unauthorized().kind, ApiResultKind.unauthorized);
    expect(const ApiResult.notFound().kind, ApiResultKind.notFound);
    expect(const ApiResult.failed(500, message: 'boom').kind, ApiResultKind.failed);
    expect(const ApiResult.offline().kind, ApiResultKind.offline);
    expect(const ApiResult.locked().kind, ApiResultKind.locked);
  });

  test('a request carries its query without inventing a user id', () {
    const request = ApiRequest.get('/internal/clients', query: {'status': 'active'});
    expect(request.method, 'GET');
    expect(request.path, '/internal/clients');
    expect(request.query['status'], 'active');
    expect(request.query.containsKey('user_id'), isFalse);
  });

  test('the transport is the only thing a page talks to', () async {
    final transport = _FakeTransport(const ApiResult.ok([1, 2, 3]));
    final result = await transport.send(const ApiRequest.get('/internal/clients'));
    expect(result.list, [1, 2, 3]);
    expect(transport.last!.path, '/internal/clients');
  });
}
