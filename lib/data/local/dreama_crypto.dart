import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over secure key storage so device uses Keychain/Keystore and tests run in memory.
abstract class DreamaKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureKeyStore implements DreamaKeyStore {
  FlutterSecureKeyStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class InMemoryKeyStore implements DreamaKeyStore {
  final Map<String, String> _map = {};

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;

  @override
  Future<void> delete(String key) async => _map.remove(key);
}

/// Authenticated AES-256-GCM cipher for local Drift SQLite health payloads.
/// Every health answer, screening result, and OGTT reading is encrypted before writing to SQLite.
class DreamaCrypto {
  DreamaCrypto(this._keyStore);

  static const _storageKeyName = 'dreama_local_db_aes256_key_v1';
  static final _algorithm = AesGcm.with256bits();

  final DreamaKeyStore _keyStore;
  SecretKey? _cachedKey;

  Future<SecretKey> _getOrCreateKey() async {
    if (_cachedKey != null) return _cachedKey!;
    final existing = await _keyStore.read(_storageKeyName);
    if (existing != null && existing.isNotEmpty) {
      final bytes = base64Decode(existing);
      if (bytes.length == 32) {
        _cachedKey = SecretKey(bytes);
        return _cachedKey!;
      }
    }

    final rng = Random.secure();
    final keyBytes = List<int>.generate(32, (_) => rng.nextInt(256));
    await _keyStore.write(_storageKeyName, base64Encode(keyBytes));
    _cachedKey = SecretKey(keyBytes);
    return _cachedKey!;
  }

  Future<String> encryptJson(Map<String, dynamic> data) async {
    final key = await _getOrCreateKey();
    final plaintext = utf8.encode(jsonEncode(data));
    final nonce = _algorithm.newNonce();
    final box = await _algorithm.encrypt(
      plaintext,
      secretKey: key,
      nonce: nonce,
    );
    return 'enc:v1:${base64Encode(box.nonce)}:${base64Encode(box.cipherText)}:${base64Encode(box.mac.bytes)}';
  }

  Future<Map<String, dynamic>> decryptJson(String encoded) async {
    if (!encoded.startsWith('enc:v1:')) {
      throw const FormatException('Unrecognized local encryption envelope.');
    }
    final parts = encoded.split(':');
    if (parts.length != 5) {
      throw const FormatException('Malformed local encryption envelope.');
    }
    final key = await _getOrCreateKey();
    final box = SecretBox(
      base64Decode(parts[3]),
      nonce: base64Decode(parts[2]),
      mac: Mac(base64Decode(parts[4])),
    );
    final clear = await _algorithm.decrypt(box, secretKey: key);
    return jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
  }
}
