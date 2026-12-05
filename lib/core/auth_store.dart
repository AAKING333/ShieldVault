import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'vault_crypto.dart';

class AuthStore {
  AuthStore({FlutterSecureStorage? storage})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  final FlutterSecureStorage _storage;
  static const _credential = 'shieldvault.credential.v1';
  static const _lockUntil = 'shieldvault.security.lock_until';
  static const _failedAttempts = 'shieldvault.security.failed_attempts';
  static const _theme = 'shieldvault.ui.theme';

  Future<String> themeMode() async {
    final value = await _storage.read(key: _theme);
    if (value == 'light' || value == 'dark') return value!;
    return 'system';
  }

  Future<void> setThemeMode(String value) =>
      _storage.write(key: _theme, value: value);

  Future<bool> isInitialized() async =>
      await _storage.containsKey(key: _credential);

  Future<Map<String, String>?> _readCredential() async {
    final value = await _storage.read(key: _credential);
    if (value == null) return null;
    final json = jsonDecode(value) as Map<String, dynamic>;
    final salt = json['salt'] as String?;
    final hash = json['hash'] as String?;
    final kind = json['kind'] as String?;
    final databaseKey = json['databaseKey'] as String?;
    if (json['version'] != 1 ||
        salt == null ||
        hash == null ||
        (kind != 'pin' && kind != 'password') ||
        databaseKey == null ||
        databaseKey.isEmpty) {
      throw const FormatException('Stored credential metadata is invalid.');
    }
    return {
      'salt': salt,
      'hash': hash,
      'kind': kind!,
      'databaseKey': databaseKey,
    };
  }

  Future<String?> credentialKind() async => (await _readCredential())?['kind'];

  Future<String?> databaseKey() async =>
      (await _readCredential())?['databaseKey'];

  String generateDatabaseKey() => base64UrlEncode(
    Uint8List.fromList(
      List<int>.generate(32, (_) => Random.secure().nextInt(256)),
    ),
  );

  Future<void> createCredential({
    required String secret,
    required bool isPin,
    required String databaseKey,
  }) async {
    if (isPin && !RegExp(r'^\d{6,12}$').hasMatch(secret)) {
      throw ArgumentError('PIN must contain 6 to 12 digits.');
    }
    if (!isPin && secret.length < 10) {
      throw ArgumentError('Password must contain at least 10 characters.');
    }
    if (databaseKey.isEmpty) throw ArgumentError('Vault key is missing.');
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => Random.secure().nextInt(256)),
    );
    final hash = await VaultCrypto.derive(secret, salt);
    await _storage.write(
      key: _credential,
      value: jsonEncode({
        'version': 1,
        'salt': base64UrlEncode(salt),
        'hash': base64UrlEncode(hash),
        'kind': isPin ? 'pin' : 'password',
        'databaseKey': databaseKey,
      }),
    );
  }

  Future<void> clearCredential() => _storage.delete(key: _credential);

  Future<bool> verifyCredential(String secret) async {
    final credential = await _readCredential();
    if (credential == null) return false;
    final candidate = await VaultCrypto.derive(
      secret,
      base64Url.decode(base64Url.normalize(credential['salt']!)),
    );
    return VaultCrypto.equalBytes(
      candidate,
      base64Url.decode(base64Url.normalize(credential['hash']!)),
    );
  }

  Future<int> failedAttempts() async =>
      int.tryParse(await _storage.read(key: _failedAttempts) ?? '') ?? 0;

  Future<void> setFailedAttempts(int value) =>
      _storage.write(key: _failedAttempts, value: '$value');

  Future<DateTime?> lockoutUntil() async {
    final value = await _storage.read(key: _lockUntil);
    if (value == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(int.parse(value));
  }

  Future<void> setLockoutUntil(DateTime? value) async {
    if (value == null) {
      await _storage.delete(key: _lockUntil);
    } else {
      await _storage.write(
        key: _lockUntil,
        value: value.millisecondsSinceEpoch.toString(),
      );
    }
  }
}
