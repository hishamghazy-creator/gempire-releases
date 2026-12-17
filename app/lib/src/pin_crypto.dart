/// The PIN maths, kept apart from the plugin so it can be tested without a
/// Windows key store.
///
/// The design is an envelope, not a direct derivation:
///
///   * the database key is 32 random bytes, made once per account and never
///     derived from the PIN;
///   * it is stored wrapped: XOR with a PBKDF2 stream from the PIN, plus an
///     HMAC tag that tells a right PIN from a wrong one;
///   * so the file's key has full entropy whatever the PIN is, two people on
///     one PC get different keys, and changing the PIN re-wraps 32 bytes
///     instead of re-encrypting the database.
///
/// What this does NOT do is make a 4-digit PIN strong. Whoever holds the
/// wrapped blob and its salt can try every PIN; the envelope only makes sure
/// that nothing else is lost when they do.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Cost of one guess. Stored in every record, so a later build can raise it
/// without stranding the records made by an older one.
const int kPinIterations = 60000;

const int kKeyBytes = 32;
const int kSaltBytes = 16;
const int _tagBytes = 32;

/// One stored PIN record: everything needed to check a PIN and unwrap the key.
/// None of it is secret on its own, and none of it is the key.
class PinRecord {
  const PinRecord({
    required this.version,
    required this.iterations,
    required this.salt,
    required this.wrapped,
    required this.tag,
  });

  static const int currentVersion = 2;

  final int version;
  final int iterations;

  /// base64 of [kSaltBytes] random bytes.
  final String salt;

  /// base64 of the database key, XORed with the PBKDF2 stream.
  final String wrapped;

  /// base64 of HMAC-SHA256 over salt||wrapped, keyed by the PBKDF2 stream's
  /// second half. A wrong PIN produces a wrong tag.
  final String tag;

  Map<String, dynamic> toJson() => {
        'v': version,
        'i': iterations,
        's': salt,
        'w': wrapped,
        't': tag,
      };

  String encode() => jsonEncode(toJson());

  /// Returns null for anything that is not a record this build understands,
  /// so a corrupt entry reads as "no PIN set here" instead of throwing inside
  /// the unlock path.
  static PinRecord? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final record = PinRecord(
        version: map['v'] as int,
        iterations: map['i'] as int,
        salt: map['s'] as String,
        wrapped: map['w'] as String,
        tag: map['t'] as String,
      );
      if (record.version != currentVersion) return null;
      if (record.iterations < 1000) return null;
      if (base64Decode(record.salt).length != kSaltBytes) return null;
      if (base64Decode(record.wrapped).length != kKeyBytes) return null;
      if (base64Decode(record.tag).length != _tagBytes) return null;
      return record;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}

class PinCrypto {
  /// Makes a fresh record and the database key that goes with it.
  static ({PinRecord record, Uint8List key}) create(
    String pin, {
    int iterations = kPinIterations,
    Uint8List? key,
    Random? random,
  }) {
    final source = random ?? Random.secure();
    final salt = _randomBytes(kSaltBytes, source);
    final databaseKey = key ?? _randomBytes(kKeyBytes, source);
    if (databaseKey.length != kKeyBytes) {
      throw ArgumentError.value(databaseKey.length, 'key', 'must be $kKeyBytes bytes');
    }
    final record = _wrap(pin, salt, databaseKey, iterations);
    return (record: record, key: databaseKey);
  }

  /// The database key, or null when the PIN is wrong.
  static Uint8List? unwrap(String pin, PinRecord record) {
    final salt = base64Decode(record.salt);
    final wrapped = base64Decode(record.wrapped);
    final expected = base64Decode(record.tag);
    final kek = pbkdf2(pin, salt, record.iterations, 64);
    final tag = Hmac(sha256, kek.sublist(32)).convert([...salt, ...wrapped]).bytes;
    if (!_constantTimeEquals(tag, expected)) return null;
    final key = Uint8List(kKeyBytes);
    for (var i = 0; i < kKeyBytes; i++) {
      key[i] = wrapped[i] ^ kek[i];
    }
    return key;
  }

  static PinRecord _wrap(String pin, Uint8List salt, Uint8List key, int iterations) {
    final kek = pbkdf2(pin, salt, iterations, 64);
    final wrapped = Uint8List(kKeyBytes);
    for (var i = 0; i < kKeyBytes; i++) {
      wrapped[i] = key[i] ^ kek[i];
    }
    final tag = Hmac(sha256, kek.sublist(32)).convert([...salt, ...wrapped]).bytes;
    return PinRecord(
      version: PinRecord.currentVersion,
      iterations: iterations,
      salt: base64Encode(salt),
      wrapped: base64Encode(wrapped),
      tag: base64Encode(tag),
    );
  }
}

/// Wrong-PIN bookkeeping, persisted next to the record so closing the app does
/// not hand the guesser a fresh allowance.
///
/// It only ever slows a person at the keyboard. Someone holding the file can
/// try PINs against the record directly and never touch this counter, which is
/// why the threat model does not claim more than that.
class AttemptLimiter {
  const AttemptLimiter({this.failures = 0, this.lockedUntil});

  static const int freeAttempts = 5;
  static const Duration baseDelay = Duration(seconds: 30);
  static const Duration maxDelay = Duration(minutes: 15);

  final int failures;
  final DateTime? lockedUntil;

  bool isLockedAt(DateTime now) {
    final until = lockedUntil;
    return until != null && now.isBefore(until);
  }

  Duration remainingAt(DateTime now) {
    final until = lockedUntil;
    if (until == null || !now.isBefore(until)) return Duration.zero;
    return until.difference(now);
  }

  AttemptLimiter afterFailure(DateTime now) {
    final next = failures + 1;
    if (next <= freeAttempts) return AttemptLimiter(failures: next);
    // Doubling from 30s reaches the 15-minute cap at the sixth step; the
    // exponent is bounded first because `Duration * int` overflows silently
    // once the wait is measured in years.
    final steps = next - freeAttempts - 1;
    final delay = steps >= 6 ? maxDelay : baseDelay * (1 << steps);
    return AttemptLimiter(
      failures: next,
      lockedUntil: now.add(delay > maxDelay ? maxDelay : delay),
    );
  }

  String encode() => jsonEncode({
        'f': failures,
        if (lockedUntil != null) 'u': lockedUntil!.toUtc().millisecondsSinceEpoch,
      });

  static AttemptLimiter tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return const AttemptLimiter();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final micros = map['u'] as int?;
      return AttemptLimiter(
        failures: (map['f'] as int?) ?? 0,
        lockedUntil: micros == null ? null : DateTime.fromMillisecondsSinceEpoch(micros, isUtc: true),
      );
    } on FormatException {
      return const AttemptLimiter();
    } on TypeError {
      return const AttemptLimiter();
    }
  }
}

/// A real random source. `Random.secure()` is backed by the platform's
/// cryptographic generator; nothing in this file may use `Random()`.
Uint8List _randomBytes(int length, Random source) {
  final bytes = Uint8List(length);
  for (var i = 0; i < length; i++) {
    bytes[i] = source.nextInt(256);
  }
  return bytes;
}

bool _constantTimeEquals(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

String hexOf(List<int> bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// PBKDF2-HMAC-SHA256. Slow on purpose: it is the only thing standing between
/// a copied key-store entry and the database key.
Uint8List pbkdf2(String password, Uint8List salt, int iterations, int length) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final blocks = (length / 32).ceil();
  final out = BytesBuilder();
  for (var block = 1; block <= blocks; block++) {
    final blockIndex = Uint8List(4)..buffer.asByteData().setUint32(0, block, Endian.big);
    var u = hmac.convert([...salt, ...blockIndex]).bytes;
    final t = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var k = 0; k < t.length; k++) {
        t[k] ^= u[k];
      }
    }
    out.add(t);
  }
  return Uint8List.sublistView(out.toBytes(), 0, length);
}
