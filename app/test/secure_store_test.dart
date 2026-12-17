/// The key store's rules, with an in-memory stand-in for the OS store.
///
/// What is proven here is the part that decides who can open which file:
/// one key per account, a wrong PIN counted and slowed, and a PIN change that
/// does not re-key the database.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/secure_store.dart';

class MemoryKeyStore implements KeyValueStore {
  final Map<String, String> data = {};

  @override
  Future<String?> read(String key) async => data[key];

  @override
  Future<void> write(String key, String value) async => data[key] = value;

  @override
  Future<void> delete(String key) async => data.remove(key);
}

void main() {
  late MemoryKeyStore kv;
  late SecureStore secure;

  setUp(() {
    kv = MemoryKeyStore();
    secure = SecureStore(keyStore: kv);
    secure.bindAccount(7);
  });

  test('a PIN opens the file it was set for, and nothing else does', () async {
    final key = await secure.setPin('123456');
    expect(await secure.hasPin, isTrue);
    expect(await secure.unlock('123456'), key);
    expect(await secure.unlock('123457'), isNull);
    // Nothing that opens the file is stored in the clear.
    expect(kv.data.values.join(), isNot(contains(key)));
    expect(kv.data.values.join(), isNot(contains('123456')));
  });

  test('two accounts on one PC get different keys, and neither loses theirs', () async {
    final seven = await secure.setPin('111111');
    secure.bindAccount(8);
    final eight = await secure.setPin('222222');
    expect(seven, isNot(eight));

    secure.bindAccount(7);
    expect(await secure.unlock('111111'), seven, reason: 'the first person can still open their queue');
    expect(await secure.unlock('222222'), isNull);

    secure.bindAccount(8);
    expect(await secure.unlock('222222'), eight);
  });

  test('a PIN change keeps the database key', () async {
    final key = await secure.setPin('123456');
    expect(await secure.changePin('123456', '567890'), key);
    expect(await secure.unlock('567890'), key);
    expect(await secure.unlock('123456'), isNull);
    expect(() => secure.changePin('000000', '999999'), throwsA(isA<PinError>()));
  });

  test('wrong PINs are counted, and the gate locks after five', () async {
    await secure.setPin('123456');
    for (var i = 0; i < 5; i++) {
      expect(await secure.unlock('000000'), isNull);
    }
    expect(await secure.lockoutRemaining(), Duration.zero);
    expect(await secure.unlock('000000'), isNull); // sixth: counted, now locked
    expect(await secure.lockoutRemaining(), greaterThan(Duration.zero));
    // The right PIN is refused while the gate is closed, and the refusal says so.
    expect(() => secure.unlock('123456'), throwsA(isA<PinError>()));
  });

  test('the right PIN clears the counter', () async {
    await secure.setPin('123456');
    await secure.unlock('000000');
    await secure.unlock('000000');
    expect(await secure.unlock('123456'), isNotNull);
    for (var i = 0; i < 5; i++) {
      await secure.unlock('000000');
    }
    expect(await secure.lockoutRemaining(), Duration.zero,
        reason: 'a good PIN resets the count, so one fumble is not a lockout');
  });

  test('forget drops this account only', () async {
    await secure.setPin('111111');
    secure.bindAccount(8);
    await secure.setPin('222222');

    secure.bindAccount(7);
    await secure.forget();
    expect(await secure.hasPin, isFalse);
    expect(await secure.unlock('111111'), isNull);

    secure.bindAccount(8);
    expect(await secure.hasPin, isTrue);
  });

  test('sign-out keeps the PIN record, a full forget does not', () async {
    await secure.setToken('session-abc');
    await secure.setServer('https://example.invalid');
    await secure.setAccount({'user_id': 7});
    await secure.setPin('123456');

    // Sign-out: token and account go, the PIN record stays so the queue opens.
    await secure.setToken(null);
    await secure.setAccount(null);
    expect(await secure.token, isNull);
    expect(await secure.hasPin, isTrue);

    await secure.forgetEverything();
    expect(await secure.hasPin, isFalse);
    expect(await secure.server, isNull);
    expect(kv.data, isEmpty);
  });

  test('a record from the earlier build blocks the open instead of looking like a fresh PC', () async {
    kv.data['pin_salt'] = 'c2FsdA==';
    kv.data['db_salt'] = 'c2FsdA==';
    kv.data['pin_check'] = 'abc';

    expect(await secure.hasLegacyPin, isTrue);
    expect(await secure.hasPin, isTrue, reason: 'the gate must not offer to make a new PIN');
    await expectLater(() => secure.unlock('123456'), throwsA(isA<LegacyPinRecordException>()));
    await expectLater(() => secure.setPin('123456'), throwsA(isA<LegacyPinRecordException>()));
    expect(kv.data.containsKey('pin:u7'), isFalse, reason: 'nothing new is minted over the old file');
  });

  test('the legacy refusal carries a stable reason for the panel to switch on', () async {
    kv.data['pin_check'] = 'abc';
    try {
      await secure.unlock('123456');
      fail('expected the legacy refusal');
    } on LegacyPinRecordException catch (e) {
      expect(e.reason, 'legacyRecord');
      expect(e.toString(), contains('earlier version'));
      expect(e.toString(), contains('still there'));
    }
  });

  test('start fresh: clearing the old record lets a new PIN be set and used', () async {
    kv.data['pin_salt'] = 'c2FsdA==';
    kv.data['db_salt'] = 'c2FsdA==';
    kv.data['pin_check'] = 'abc';

    await secure.forgetLegacyRecord();
    expect(await secure.hasLegacyPin, isFalse);
    expect(await secure.hasPin, isFalse);

    final key = await secure.setPin('123456');
    expect(await secure.unlock('123456'), key);
  });

  test('no account bound means no PIN is set or checked', () async {
    final unbound = SecureStore(keyStore: MemoryKeyStore());
    expect(() => unbound.setPin('123456'), throwsA(isA<PinError>()));
    expect(await unbound.unlock('123456'), isNull);
    expect(await unbound.hasPin, isFalse);
  });
}
