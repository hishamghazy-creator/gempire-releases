/// Every verb the API layer builds actually leaves the process.
///
/// `PageApi` in the desktop app already builds PATCH, PUT and DELETE requests.
/// The transport used to answer "Unsupported method" for anything but GET and
/// POST, so those pages failed at runtime with `ApiResult.failed(0)` - a
/// network-shaped answer to a bug in the transport. These tests pin the real
/// behaviour: the verb, the path, the body, and one call per request.
library;

import 'dart:convert';

import 'package:gempire_sync/gempire_sync.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  late List<http.Request> seen;

  HttpApiTransport transportFor(http.Response Function(http.Request) answer) {
    seen = [];
    return HttpApiTransport(
      baseUrl: 'https://api.example',
      sessionToken: 'session-token',
      client: MockClient((request) async {
        seen.add(request);
        return answer(request);
      }),
    );
  }

  test('PATCH goes out as PATCH, with its body and the session cookie', () async {
    final transport = transportFor((_) => http.Response('{"ok":true}', 200));

    final result = await transport.send(
      const ApiRequest(method: 'PATCH', path: '/internal/clients/7', body: {'status': 'active'}),
    );

    expect(result.kind, ApiResultKind.ok);
    expect(seen, hasLength(1));
    expect(seen.single.method, 'PATCH');
    expect(seen.single.url.toString(), 'https://api.example/internal/clients/7');
    expect(jsonDecode(seen.single.body), {'status': 'active'});
    expect(seen.single.headers['cookie'], 'internal_session=session-token');
  });

  test('PUT goes out as PUT: the username change has no other way to land', () async {
    final transport = transportFor((_) => http.Response('{"ok":true}', 200));

    await transport.send(
      const ApiRequest(
        method: 'PUT',
        path: '/internal-auth/username',
        body: {'current_password': 'a', 'new_username': 'b'},
      ),
    );

    expect(seen.single.method, 'PUT');
    expect(jsonDecode(seen.single.body), {'current_password': 'a', 'new_username': 'b'});
  });

  test('a verb nobody builds is refused here, not sent', () async {
    final transport = transportFor((_) => http.Response('{}', 200));

    final result = await transport.send(const ApiRequest(method: 'FETCH', path: '/internal/clients'));

    expect(result.kind, ApiResultKind.failed);
    expect(result.status, 0);
    expect(seen, isEmpty, reason: 'an unknown verb must not reach the network');
  });

  test('DELETE goes out as DELETE with no body', () async {
    final transport = transportFor((_) => http.Response('', 204));

    final result = await transport.send(const ApiRequest(method: 'DELETE', path: '/internal/clients/7'));

    expect(result.kind, ApiResultKind.ok);
    expect(seen.single.method, 'DELETE');
    expect(seen.single.body, isEmpty);
  });

  test('a scoped GET is still one GET with its query and no body', () async {
    final transport = transportFor((_) => http.Response('{"items":[]}', 200));

    await transport.send(const ApiRequest.get('/internal/clients', query: {'status': 'active'}));

    expect(seen, hasLength(1), reason: 'one refresh is one call');
    expect(seen.single.method, 'GET');
    expect(seen.single.url.queryParameters, {'status': 'active'});
    expect(seen.single.body, isEmpty);
    expect(seen.single.url.path, '/internal/clients');
  });

  test('a refusal keeps its status and the server sentence', () async {
    final transport = transportFor((_) => http.Response('{"detail":"current password is wrong"}', 400));

    final result = await transport.send(
      const ApiRequest(method: 'POST', path: '/internal-auth/change-password', body: {}),
    );

    expect(result.kind, ApiResultKind.failed);
    expect(result.status, 400);
    expect(result.message, 'current password is wrong');
  });
}
