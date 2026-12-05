import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../core/vault_crypto.dart';
import 'models.dart';

class VaultBackup {
  const VaultBackup({
    required this.createdAt,
    required this.cards,
    required this.documents,
    required this.subscriptions,
    required this.settings,
  });

  final DateTime createdAt;
  final List<VaultCard> cards;
  final List<DocumentScan> documents;
  final List<Subscription> subscriptions;
  final AppSettings settings;

  Map<String, Object?> toJson() => {
    'format': 'ShieldVault',
    'version': 1,
    'createdAt': createdAt.toIso8601String(),
    'cards': cards.map((card) => card.toMap()).toList(),
    'documents': documents
        .map(
          (document) => {
            ...document.toMap(),
            'image_bytes': document.imageBytes == null
                ? null
                : base64Encode(document.imageBytes!),
          },
        )
        .toList(),
    'subscriptions': subscriptions.map((item) => item.toMap()).toList(),
    'settings': settings.toMap(),
  };

  factory VaultBackup.fromJson(Map<String, Object?> json) {
    if (json['format'] != 'ShieldVault' || json['version'] != 1) {
      throw const FormatException('Unsupported ShieldVault backup format.');
    }
    final cards = (json['cards'] as List)
        .map(
          (item) => VaultCard.fromMap(Map<String, Object?>.from(item as Map)),
        )
        .toList();
    final documents = (json['documents'] as List).map((item) {
      final map = Map<String, Object?>.from(item as Map);
      final encoded = map['image_bytes'] as String?;
      if (encoded != null) {
        map['image_bytes'] = base64Decode(encoded);
      }
      return DocumentScan.fromMap(map);
    }).toList();
    final subscriptions = (json['subscriptions'] as List)
        .map(
          (item) =>
              Subscription.fromMap(Map<String, Object?>.from(item as Map)),
        )
        .toList();
    return VaultBackup(
      createdAt: DateTime.parse(json['createdAt'] as String),
      cards: cards,
      documents: documents,
      subscriptions: subscriptions,
      settings: AppSettings.fromMap(
        Map<String, Object?>.from(json['settings'] as Map),
      ),
    );
  }
}

class BackupCodec {
  static const maxFileBytes = 64 * 1024 * 1024;

  static Future<Uint8List> encryptBackup(
    VaultBackup backup,
    String password,
  ) async {
    _validatePassword(password);
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => Random.secure().nextInt(256)),
    );
    final key = await VaultCrypto.derive(password, salt);
    final plaintext = Uint8List.fromList(
      utf8.encode(jsonEncode(backup.toJson())),
    );
    final payload = await VaultCrypto.encrypt(plaintext, key);
    final envelope = {
      'magic': 'SHIELDVAULT',
      'version': 1,
      'cipher': 'AES-256-GCM',
      'kdf': 'Argon2id',
      'salt': base64Encode(salt),
      'payload': base64Encode(payload),
    };
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(envelope)));
    if (bytes.length > maxFileBytes) {
      throw const FormatException('Backup exceeds the 64 MB safety limit.');
    }
    return bytes;
  }

  static Future<VaultBackup> decryptBackup(
    Uint8List fileBytes,
    String password,
  ) async {
    _validatePassword(password);
    if (fileBytes.length > maxFileBytes) {
      throw const FormatException('Backup exceeds the 64 MB safety limit.');
    }
    final envelope = jsonDecode(utf8.decode(fileBytes)) as Map<String, dynamic>;
    if (envelope['magic'] != 'SHIELDVAULT' || envelope['version'] != 1) {
      throw const FormatException(
        'This is not a supported ShieldVault backup.',
      );
    }
    if (envelope['cipher'] != 'AES-256-GCM' || envelope['kdf'] != 'Argon2id') {
      throw const FormatException(
        'Backup encryption settings are unsupported.',
      );
    }
    final salt = base64Decode(envelope['salt'] as String);
    final payload = base64Decode(envelope['payload'] as String);
    final key = await VaultCrypto.derive(password, salt);
    final plaintext = await VaultCrypto.decrypt(payload, key);
    final json = jsonDecode(utf8.decode(plaintext)) as Map<String, dynamic>;
    return VaultBackup.fromJson(Map<String, Object?>.from(json));
  }

  static void _validatePassword(String password) {
    if (password.length < 12) {
      throw ArgumentError('Use a backup password of at least 12 characters.');
    }
  }
}
