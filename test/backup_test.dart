import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shieldvault/data/backup_service.dart';
import 'package:shieldvault/data/models.dart';

void main() {
  test('encrypted backup round-trips all vault records', () async {
    final card = VaultCard.newCard(
      name: 'CNIC',
      kind: CardKind.official,
      number: '12345-6789012-3',
      expiryMonth: 12,
      expiryYear: 2030,
      checklist: const ['Photo', 'Fee'],
    );
    final document = DocumentScan.newDocument(
      title: 'Passport scan',
      category: DocumentCategory.travel,
      referenceNumber: 'AB1234567',
      imageBytes: Uint8List.fromList([1, 2, 3, 4, 255]),
    );
    final subscription = Subscription.newSubscription(
      name: 'Cloud storage',
      category: 'Software',
      amount: 9.99,
      cycle: BillingCycle.monthly,
      nextBillingDate: DateTime(2030, 2, 1),
      cardId: card.id,
    );
    final backup = VaultBackup(
      createdAt: DateTime(2030, 1, 1),
      cards: [card],
      documents: [document],
      subscriptions: [subscription],
      settings: const AppSettings(currency: 'USD', monthlyBudget: 100),
    );
    final encrypted = await BackupCodec.encryptBackup(
      backup,
      'correct horse battery staple',
    );
    expect(utf8Contains(encrypted, 'Passport scan'), isFalse);
    final restored = await BackupCodec.decryptBackup(
      encrypted,
      'correct horse battery staple',
    );
    expect(restored.cards.single.number, card.number);
    expect(restored.documents.single.imageBytes, document.imageBytes);
    expect(restored.subscriptions.single.cardId, card.id);
    expect(restored.settings.currency, 'USD');
  });

  test('wrong password and tampering are rejected', () async {
    final backup = VaultBackup(
      createdAt: DateTime(2030),
      cards: const [],
      documents: const [],
      subscriptions: const [],
      settings: const AppSettings(),
    );
    final encrypted = await BackupCodec.encryptBackup(
      backup,
      'a-long-backup-password',
    );
    await expectLater(
      BackupCodec.decryptBackup(encrypted, 'a-wrong-backup-password'),
      throwsA(anything),
    );
    final tampered = Uint8List.fromList(encrypted);
    tampered[tampered.length - 1] ^= 1;
    await expectLater(
      BackupCodec.decryptBackup(tampered, 'a-long-backup-password'),
      throwsA(anything),
    );
  });
}

bool utf8Contains(List<int> bytes, String value) {
  final text = String.fromCharCodes(bytes);
  return text.contains(value);
}
