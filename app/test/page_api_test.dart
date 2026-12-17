/// The app's half of the page seam: a locked app makes no calls, and a fake
/// transport is enough to test a page.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/page_api.dart';
import 'package:gempire_sync/gempire_sync.dart';

class _CountingTransport implements ApiTransport {
  int calls = 0;
  @override
  Future<ApiResult> send(ApiRequest request) async {
    calls++;
    return const ApiResult.ok({'ok': true});
  }
}

void main() {
  test('a signed-out or locked app sends nothing', () async {
    final app = AppState();
    addTearDown(app.dispose);
    final transport = _CountingTransport();
    final api = PageApi(app: app, transport: transport);

    final result = await api.get('/internal/clients');

    expect(result.kind, ApiResultKind.locked);
    expect(transport.calls, 0, reason: 'nothing may leave the process behind the PIN');
  });

  test('a page test needs no network: the fake answers what it is given', () async {
    final api = PageApi.fake(const ApiResult.ok([1, 2]));
    final result = await api.get('/internal/anything');
    expect(result.list, [1, 2]);
  });
}
