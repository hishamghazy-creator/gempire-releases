/// The floor, pressed: three characters refused, four accepted, through the
/// same `SecureStore` the gate calls. No widget, no plugin, no file on disk -
/// a memory key store, so the test is about the rule and not about Windows.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/secure_store.dart';

class _MemoryKeyStore implements KeyValueStore {
  final _values = <String, String>{};
  @override
  Future<String?> read(String key) async => _values[key];
  @override
  Future<void> write(String key, String value) async => _values[key] = value;
  @override
  Future<void> delete(String key) async => _values.remove(key);
}

SecureStore _store() => SecureStore(keyStore: _MemoryKeyStore())..bindAccount(7);

void main() {
  test('setting a three-character PIN is refused and writes nothing', () async {
    final store = _store();
    await expectLater(
      store.setPin('123'),
      throwsA(isA<PinError>().having((e) => e.reason, 'reason', 'tooShort')),
    );
    expect(await store.hasPin, isFalse, reason: 'a refused PIN must leave no record behind');
  });

  test('a four-character PIN is accepted and opens the store again', () async {
    final store = _store();
    await store.setPin('1234');
    expect(await store.hasPin, isTrue);
    expect(await store.unlock('1234'), isNotNull, reason: 'the PIN it accepted must open it');
    expect(await store.unlock('9999'), isNull, reason: 'and a wrong one must not');
  });

  test('changing to a three-character PIN is refused and leaves the old one working', () async {
    final store = _store();
    await store.setPin('1234');
    await expectLater(
      store.changePin('1234', '12'),
      throwsA(isA<PinError>().having((e) => e.reason, 'reason', 'tooShort')),
    );
    expect(await store.unlock('1234'), isNotNull, reason: 'the old PIN still opens the file');
  });
}
