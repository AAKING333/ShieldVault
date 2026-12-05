import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class VaultCrypto {
  static final _argon2 = Argon2id(
    memory: 64 * 1024,
    parallelism: 1,
    iterations: 2,
    hashLength: 32,
  );
  static final _aes = AesGcm.with256bits();
  static const _macLength = 16;

  static Future<Uint8List> derive(String secret, Uint8List salt) async {
    final key = await _argon2.deriveKeyFromPassword(
      password: secret,
      nonce: salt,
    );
    return Uint8List.fromList(await key.extractBytes());
  }

  static Future<Uint8List> encrypt(Uint8List plaintext, Uint8List key) async {
    final box = await _aes.encrypt(plaintext, secretKey: SecretKey(key));
    return box.concatenation();
  }

  static Future<Uint8List> decrypt(Uint8List payload, Uint8List key) async {
    final box = SecretBox.fromConcatenation(
      payload,
      nonceLength: _aes.nonceLength,
      macLength: _macLength,
    );
    return Uint8List.fromList(
      await _aes.decrypt(box, secretKey: SecretKey(key)),
    );
  }

  static bool equalBytes(List<int> left, List<int> right) {
    if (left.length != right.length) return false;
    var difference = 0;
    for (var i = 0; i < left.length; i++) {
      difference |= left[i] ^ right[i];
    }
    return difference == 0;
  }
}
