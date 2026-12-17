/// The PIN maths, with no Windows and no plugin: the parts that decide whether
/// a stolen file can be opened.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gempire_desktop/src/pin_crypto.dart';

Uint8List _bytes(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  group('pbkdf2', () {
    // Published PBKDF2-HMAC-SHA256 vectors. If these drift, every PIN in the
    // field stops opening its database.
    test('matches the published SHA-256 vectors', () {
      expect(hexOf(pbkdf2('password', _bytes('salt'), 1, 32)),
          '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
      expect(hexOf(pbkdf2('password', _bytes('salt'), 4096, 32)),
          'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a');
      expect(hexOf(pbkdf2('password', _bytes('salt'), 4096, 40)),
          'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a'
          'f7ad98c1b458ce3f');
      expect(
          hexOf(pbkdf2('passwordPASSWORDpassword', _bytes('saltSALTsaltSALTsaltSALTsaltSALTsalt'), 4096, 40)),
          '348c89dbcbd32b2f32d814b8116e84cf2b17347ebc1800181c4e2a1fb8dd53e1'
          'c635518c7dac47e9');
    });
  });

  group('the wrapped key', () {
    test('the right PIN gives the key back, a wrong one gives nothing', () {
      final made = PinCrypto.create('1234', iterations: 1000);
      expect(made.key.length, 32);
      expect(hexOf(PinCrypto.unwrap('1234', made.record)!), hexOf(made.key));
      expect(PinCrypto.unwrap('1235', made.record), isNull);
      expect(PinCrypto.unwrap('', made.record), isNull);
    });

    test('the record does not contain the key, and two records of the same PIN differ', () {
      final a = PinCrypto.create('1234', iterations: 1000);
      final b = PinCrypto.create('1234', iterations: 1000);
      expect(a.record.encode().contains(hexOf(a.key)), isFalse);
      expect(a.record.encode().contains(base64Encode(a.key)), isFalse);
      expect(hexOf(a.key), isNot(hexOf(b.key)), reason: 'the key is random, not derived from the PIN');
      expect(a.record.salt, isNot(b.record.salt));
    });

    test('a tampered record does not unwrap', () {
      final made = PinCrypto.create('1234', iterations: 1000);
      final wrapped = base64Decode(made.record.wrapped);
      wrapped[0] ^= 0x01;
      final tampered = PinRecord(
        version: made.record.version,
        iterations: made.record.iterations,
        salt: made.record.salt,
        wrapped: base64Encode(wrapped),
        tag: made.record.tag,
      );
      expect(PinCrypto.unwrap('1234', tampered), isNull);
    });

    test('a record from another version reads as no PIN rather than throwing', () {
      expect(PinRecord.tryDecode(null), isNull);
      expect(PinRecord.tryDecode('not json'), isNull);
      expect(PinRecord.tryDecode('{"v":1,"i":60000,"s":"","w":"","t":""}'), isNull);
      expect(PinRecord.tryDecode('{"v":2}'), isNull);
    });

    test('salts are not repeated', () {
      final salts = <String>{};
      for (var i = 0; i < 500; i++) {
        salts.add(PinCrypto.create('1234', iterations: 1000).record.salt);
      }
      expect(salts, hasLength(500));
    });

    test('the default cost is what the record stores', () {
      expect(kPinIterations, 60000);
      final made = PinCrypto.create('1234', iterations: 1000);
      expect(made.record.iterations, 1000);
      expect(PinRecord.tryDecode(made.record.encode())!.iterations, 1000,
          reason: 'a later build can raise the cost without stranding old records');
    });
  });

  group('attempt limiter', () {
    test('five free tries, then a growing wait that is capped', () {
      var limiter = const AttemptLimiter();
      final t0 = DateTime.utc(2026, 12, 17, 9);
      for (var i = 0; i < AttemptLimiter.freeAttempts; i++) {
        limiter = limiter.afterFailure(t0);
        expect(limiter.isLockedAt(t0), isFalse, reason: 'try ${i + 1} is still free');
      }
      limiter = limiter.afterFailure(t0);
      expect(limiter.isLockedAt(t0), isTrue);
      expect(limiter.remainingAt(t0), const Duration(seconds: 30));
      expect(limiter.isLockedAt(t0.add(const Duration(seconds: 31))), isFalse);

      var capped = limiter;
      for (var i = 0; i < 40; i++) {
        capped = capped.afterFailure(t0);
      }
      expect(capped.remainingAt(t0), AttemptLimiter.maxDelay);
    });

    test('the counter survives a restart', () {
      final t0 = DateTime.utc(2026, 12, 17, 9);
      final locked = const AttemptLimiter().afterFailure(t0).afterFailure(t0).afterFailure(t0)
          .afterFailure(t0).afterFailure(t0).afterFailure(t0);
      final reread = AttemptLimiter.tryDecode(locked.encode());
      expect(reread.failures, 6);
      expect(reread.isLockedAt(t0), isTrue);
    });
  });
}
