import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Everything secret lives here: the session token and the key that opens the
/// local database. On Windows this is DPAPI / Credential Manager; nothing
/// secret is ever written into the SQLite file or a config file.
class SecureStore {
  SecureStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
              wOptions: WindowsOptions(useBackwardCompatibility: false),
            );

  final FlutterSecureStorage _storage;

  static const _kToken = 'session_token';
  static const _kAccount = 'account';
  static const _kPinSalt = 'pin_salt';
  static const _kPinCheck = 'pin_check';
  static const _kServer = 'server_address';

  Future<String?> get token => _storage.read(key: _kToken);
  Future<void> setToken(String? value) =>
      value == null ? _storage.delete(key: _kToken) : _storage.write(key: _kToken, value: value);

  Future<Map<String, dynamic>?> get account async {
    final raw = await _storage.read(key: _kAccount);
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> setAccount(Map<String, dynamic>? value) => value == null
      ? _storage.delete(key: _kAccount)
      : _storage.write(key: _kAccount, value: jsonEncode(value));

  Future<String?> get server => _storage.read(key: _kServer);
  Future<void> setServer(String value) => _storage.write(key: _kServer, value: value);

  Future<bool> get hasPin async => (await _storage.read(key: _kPinSalt)) != null;

  /// Sets the PIN that unlocks this PC. The PIN itself is never stored: a
  /// derived key is checked against a verifier, and a second derivation (with
  /// a different salt) is the database key, so a wrong PIN cannot open the
  /// database even if the verifier is bypassed.
  Future<String> setPin(String pin) async {
    final salt = _randomBytes(16);
    final dbSalt = _randomBytes(16);
    await _storage.write(key: _kPinSalt, value: base64Encode(salt));
    await _storage.write(key: 'db_salt', value: base64Encode(dbSalt));
    await _storage.write(key: _kPinCheck, value: _hex(pbkdf2(pin, salt, 60000, 32)));
    return _hex(pbkdf2(pin, dbSalt, 60000, 32));
  }

  /// Returns the database key when the PIN is right, null when it is not.
  Future<String?> unlock(String pin) async {
    final salt = await _storage.read(key: _kPinSalt);
    final check = await _storage.read(key: _kPinCheck);
    final dbSalt = await _storage.read(key: 'db_salt');
    if (salt == null || check == null || dbSalt == null) return null;
    if (_hex(pbkdf2(pin, base64Decode(salt), 60000, 32)) != check) return null;
    return _hex(pbkdf2(pin, base64Decode(dbSalt), 60000, 32));
  }

  Future<void> forget() async {
    await _storage.delete(key: _kToken);
    await _storage.delete(key: _kAccount);
    await _storage.delete(key: _kPinSalt);
    await _storage.delete(key: _kPinCheck);
    await _storage.delete(key: 'db_salt');
  }
}

Uint8List _randomBytes(int length) {
  final bytes = Uint8List(length);
  final seed = DateTime.now().microsecondsSinceEpoch;
  var state = seed;
  for (var i = 0; i < length; i++) {
    state = (state * 6364136223846793005 + 1442695040888963407) & 0xFFFFFFFFFFFFFFFF;
    bytes[i] = (state >> 33) & 0xFF;
  }
  return bytes;
}

String _hex(List<int> bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// PBKDF2-HMAC-SHA256. Slow on purpose: a 4-digit PIN has to cost an attacker
/// something.
Uint8List pbkdf2(String password, Uint8List salt, int iterations, int length) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final blocks = (length / 32).ceil();
  final out = BytesBuilder();
  for (var block = 1; block <= blocks; block++) {
    final blockIndex = Uint8List(4)..buffer.asByteData().setUint32(0, block);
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
