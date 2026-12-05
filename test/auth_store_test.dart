import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shieldvault/core/auth_store.dart';

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('credential rotation preserves the database key', () async {
    final store = AuthStore();
    await store.createCredential(
      secret: '246810',
      isPin: true,
      databaseKey: 'database-key',
    );

    expect(await store.verifyCredential('246810'), isTrue);
    expect(await store.credentialKind(), 'pin');
    expect(await store.databaseKey(), 'database-key');

    await store.createCredential(
      secret: 'new-password',
      isPin: false,
      databaseKey: 'database-key',
    );

    expect(await store.verifyCredential('246810'), isFalse);
    expect(await store.verifyCredential('new-password'), isTrue);
    expect(await store.credentialKind(), 'password');
    expect(await store.databaseKey(), 'database-key');
  });

  test(
    'rejected credential changes leave the current credential valid',
    () async {
      final store = AuthStore();
      await store.createCredential(
        secret: '246810',
        isPin: true,
        databaseKey: 'database-key',
      );

      await expectLater(
        store.createCredential(
          secret: '123',
          isPin: true,
          databaseKey: 'database-key',
        ),
        throwsArgumentError,
      );

      expect(await store.verifyCredential('246810'), isTrue);
      expect(await store.databaseKey(), 'database-key');
    },
  );
}
