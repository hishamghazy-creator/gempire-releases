import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/main.dart';
import 'package:gempire_desktop/src/app_state.dart';
import 'package:gempire_desktop/src/screens/sign_in.dart';
import 'package:gempire_desktop/src/secure_store.dart';

class _RecoveringStore implements KeyValueStore {
  int failuresLeft = 2;
  int reads = 0;

  @override
  Future<String?> read(String key) async {
    reads++;
    if (failuresLeft > 0) {
      failuresLeft--;
      throw StateError('sentinel-private-storage-detail');
    }
    return null;
  }

  @override
  Future<void> write(String key, String value) async =>
      throw StateError('startup must not write to the account store');

  @override
  Future<void> delete(String key) async =>
      throw StateError('startup must not delete from the account store');
}

void main() {
  testWidgets('startup failure and a failed Retry never report healthy', (
    tester,
  ) async {
    final store = _RecoveringStore();
    final app = AppState(secure: SecureStore(keyStore: store));
    addTearDown(app.dispose);
    var heartbeats = 0;
    await tester.pumpWidget(
      GempireDesktopApp(
        app: app,
        startupHeartbeat: () async {
          heartbeats++;
        },
      ),
    );
    await tester.pumpAndSettle();

    final retry = find.byKey(const ValueKey('startup-storage-retry'));
    expect(retry, findsOneWidget);
    expect(find.byType(SignInScreen), findsNothing);
    expect(
      find.textContaining('sentinel-private-storage-detail'),
      findsNothing,
    );
    expect(heartbeats, 0);
    expect(store.reads, 1);

    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsOneWidget);
    expect(heartbeats, 0);
    expect(store.reads, 2);

    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(store.reads, 4);
    expect(heartbeats, 1);
    await tester.pump(const Duration(seconds: 1));
    expect(heartbeats, 1);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
