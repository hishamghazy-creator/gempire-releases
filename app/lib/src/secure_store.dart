import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'pin_crypto.dart';
import 'strings.dart';

/// Where the key store's bytes actually live. On Windows that is the
/// `flutter_secure_storage` plugin: a DPAPI-protected file in the app's
/// support directory, wrapped with a key the plugin keeps per Windows user.
/// It protects the values from another Windows account and from a disk pulled
/// out of the machine; it does not protect them from a program running as the
/// same Windows user, which is what the threat model says out loud.
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class OsKeyValueStore implements KeyValueStore {
  OsKeyValueStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              wOptions: WindowsOptions(useBackwardCompatibility: false),
            );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// A PIN problem the person can act on. `toString` is the sentence the screen
/// shows, with no "Bad state:" prefix.
///
/// [reason] is the stable word for the panel to switch on, so the screens do
/// not have to parse a sentence: `wrongPin`, `locked`, `noPin`, `legacyRecord`.
class PinError implements Exception {
  PinError(this.message, {this.reason = 'wrongPin'});
  final String message;
  final String reason;
  @override
  String toString() => message;
}

/// The PIN record the earlier build wrote: three fixed keys, no account, and a
/// database key derived straight from the PIN. This build cannot open a file
/// with it, and must not pretend the PC is fresh: doing that mints a new random
/// key and then fails to open the file that is still sitting there.
///
/// No Windows build has ever shipped, so this is a development-machine case,
/// not a customer one. It still has to end somewhere sensible.
class LegacyPinRecordException extends PinError {
  LegacyPinRecordException()
      : super(
          'This PC has data from an earlier version of the program. The data is still there. '
          'Start fresh on this PC, or call the administrator.',
          reason: 'legacyRecord',
        );
}

/// Everything secret lives here: the session token, the account, and the
/// wrapped database key.
///
/// The PIN is never stored and neither is the database key: the key store holds
/// a 32-byte random key wrapped under a PBKDF2 stream from the PIN, plus an
/// HMAC tag that tells a right PIN from a wrong one. Every record is per
/// account, so two people on one PC never share a key.
class SecureStore {
  SecureStore({KeyValueStore? keyStore}) : _kv = keyStore ?? OsKeyValueStore();

  final KeyValueStore _kv;

  /// The earlier build's keys. Read only, to recognise a PC that ran it.
  static const _kLegacyPinKeys = ['pin_salt', 'db_salt', 'pin_check'];

  static const _kToken = 'session_token';
  static const _kAccount = 'account';
  static const _kServer = 'server_address';

  /// The account the PIN calls act on. Empty until [bindAccount] runs, which
  /// the app does as soon as it knows who is signed in.
  String _account = '';

  String get accountScope => _account;

  /// Binds every following PIN call to this account's records. Signing out does
  /// not unbind: the record has to stay readable so the queue can be opened
  /// again by the same person.
  void bindAccount(int userId) {
    _account = 'u$userId';
  }

  String _pinKey() => 'pin:$_account';
  String _attemptKey() => 'pin_attempts:$_account';

  Future<String?> get token => _kv.read(_kToken);
  Future<void> setToken(String? value) =>
      value == null ? _kv.delete(_kToken) : _kv.write(_kToken, value);

  Future<Map<String, dynamic>?> get account async {
    final raw = await _kv.read(_kAccount);
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> setAccount(Map<String, dynamic>? value) =>
      value == null ? _kv.delete(_kAccount) : _kv.write(_kAccount, jsonEncode(value));

  Future<String?> get server => _kv.read(_kServer);
  Future<void> setServer(String value) => _kv.write(_kServer, value);

  /// True when this account has a PIN on this PC. The gate uses it to choose
  /// between "choose a PIN" and "enter your PIN".
  /// True when this account has a PIN on this PC, or when the PC still carries
  /// a record from the earlier build. The second case counts, because the gate
  /// must not offer to make a new PIN over a file that already exists.
  Future<bool> get hasPin async =>
      PinRecord.tryDecode(await _kv.read(_pinKey())) != null || await hasLegacyPin;

  /// True when the earlier build left its record here.
  Future<bool> get hasLegacyPin async {
    for (final key in _kLegacyPinKeys) {
      if (await _kv.read(key) != null) return true;
    }
    return false;
  }

  /// Drops the earlier build's record so a fresh PIN can be set.
  ///
  /// This only clears the key store. The file that record opened is the
  /// caller's problem: "start fresh on this PC" deletes it and pulls again,
  /// and that is why this method exists as a separate step rather than being
  /// folded into [setPin].
  Future<void> forgetLegacyRecord() async {
    for (final key in _kLegacyPinKeys) {
      await _kv.delete(key);
    }
  }

  /// Sets the PIN for the bound account and returns the database key for it.
  /// A fresh random database key is made here: the PIN wraps it, it is never
  /// derived from the PIN.
  Future<String> setPin(String pin) async {
    if (_account.isEmpty) {
      throw PinError('No account is signed in on this PC.', reason: 'noAccount');
    }
    if (pin.length < Ar.minPinDigits) {
      throw PinError('At least ${Ar.minPinDigits} digits.', reason: 'tooShort');
    }
    if (await hasLegacyPin) throw LegacyPinRecordException();
    final made = PinCrypto.create(pin);
    await _kv.write(_pinKey(), made.record.encode());
    await _kv.delete(_attemptKey());
    return hexOf(made.key);
  }

  /// Re-wraps the same database key under a new PIN. The file is not touched,
  /// so a PIN change cannot lose the queue. Throws when [oldPin] is wrong.
  Future<String> changePin(String oldPin, String newPin) async {
    if (_account.isEmpty) {
      throw PinError('No account is signed in on this PC.', reason: 'noAccount');
    }
    final record = PinRecord.tryDecode(await _kv.read(_pinKey()));
    if (record == null) {
      if (await hasLegacyPin) throw LegacyPinRecordException();
      throw PinError('There is no PIN on this PC yet.', reason: 'noPin');
    }
    final key = PinCrypto.unwrap(oldPin, record);
    if (key == null) throw PinError('That PIN does not open this PC.', reason: 'wrongPin');
    if (newPin.length < Ar.minPinDigits) {
      throw PinError('At least ${Ar.minPinDigits} digits.', reason: 'tooShort');
    }
    final made = PinCrypto.create(newPin, key: key);
    await _kv.write(_pinKey(), made.record.encode());
    await _kv.delete(_attemptKey());
    return hexOf(made.key);
  }

  /// The database key when the PIN is right, null when it is not.
  ///
  /// Throws [PinError] while the attempt limiter is holding this account off:
  /// a wrong PIN and a locked gate are different things and the screen says so.
  Future<String?> unlock(String pin) async {
    if (_account.isEmpty) return null;
    final record = PinRecord.tryDecode(await _kv.read(_pinKey()));
    if (record == null) {
      if (await hasLegacyPin) throw LegacyPinRecordException();
      return null;
    }

    final limiter = AttemptLimiter.tryDecode(await _kv.read(_attemptKey()));
    final now = DateTime.now().toUtc();
    if (limiter.isLockedAt(now)) {
      final wait = limiter.remainingAt(now);
      final minutes = (wait.inSeconds / 60).ceil();
      throw PinError(
        'Too many wrong PINs. Try again in ${minutes < 1 ? 'a minute' : '$minutes minutes'}.',
        reason: 'locked',
      );
    }

    final key = PinCrypto.unwrap(pin, record);
    if (key == null) {
      await _kv.write(_attemptKey(), limiter.afterFailure(now).encode());
      return null;
    }
    if (limiter.failures != 0) await _kv.delete(_attemptKey());
    return hexOf(key);
  }

  /// How long the gate is holding this account off, for the screen to say it.
  Future<Duration> lockoutRemaining() async {
    if (_account.isEmpty) return Duration.zero;
    final limiter = AttemptLimiter.tryDecode(await _kv.read(_attemptKey()));
    return limiter.remainingAt(DateTime.now().toUtc());
  }

  /// Drops this account's PIN and attempt record. The file it opens stays on
  /// disk and becomes unreadable, which is the point: nothing here deletes the
  /// queue behind the person's back.
  Future<void> forget() async {
    if (_account.isEmpty) return;
    await _kv.delete(_pinKey());
    await _kv.delete(_attemptKey());
    await forgetLegacyRecord();
  }

  /// Drops everything this app put in the key store, including the token and
  /// the server address. Used by an explicit "forget this PC", never by
  /// sign-out (sign-out has to keep the PIN record so the queue survives).
  Future<void> forgetEverything() async {
    await _kv.delete(_kToken);
    await _kv.delete(_kAccount);
    await _kv.delete(_kServer);
    await _kv.delete(_pinKey());
    await _kv.delete(_attemptKey());
  }
}
