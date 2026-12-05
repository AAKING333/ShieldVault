import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite_sqlcipher/sqflite.dart';

import 'models.dart';

class VaultRepository {
  VaultRepository._(this._database);

  final Database _database;
  bool _closed = false;

  static Future<String> _databasePath() async =>
      p.join(await getDatabasesPath(), 'shieldvault_encrypted.db');

  static Future<VaultRepository> open(
    String encryptionKey, {
    bool create = false,
  }) async {
    final path = await _databasePath();
    final exists = await File(path).exists();
    if (!create && !exists) {
      throw StateError(
        'The encrypted vault database is missing. Restore a backup or clear app data before creating a new vault.',
      );
    }
    if (create && exists) {
      throw StateError(
        'Vault data already exists but its credential is missing. Clear app data before creating a new vault.',
      );
    }
    final database = await openDatabase(
      path,
      version: 1,
      password: encryptionKey,
      onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE cards (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            kind TEXT NOT NULL,
            number TEXT NOT NULL,
            issuer TEXT,
            holder_name TEXT,
            expiry_month INTEGER,
            expiry_year INTEGER,
            notes TEXT,
            color INTEGER NOT NULL,
            status TEXT NOT NULL,
            checklist TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE documents (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            category TEXT NOT NULL,
            reference_number TEXT,
            image_bytes BLOB,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE subscriptions (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            amount REAL NOT NULL,
            cycle TEXT NOT NULL,
            next_billing_date INTEGER NOT NULL,
            card_id TEXT REFERENCES cards(id) ON DELETE SET NULL,
            status TEXT NOT NULL,
            notes TEXT,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE settings (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            notifications_enabled INTEGER NOT NULL,
            reminder_days TEXT NOT NULL,
            auto_lock_minutes INTEGER NOT NULL,
            capture_protection INTEGER NOT NULL,
            monthly_budget REAL NOT NULL,
            currency TEXT NOT NULL,
            last_backup_at INTEGER
          )
        ''');
        await db.insert('settings', const AppSettings().toMap());
      },
    );
    return VaultRepository._(database);
  }

  static Future<void> deleteDatabase() async {
    await databaseFactory.deleteDatabase(await _databasePath());
  }

  Future<List<VaultCard>> getCards() async {
    final rows = await _database.query('cards', orderBy: 'created_at DESC');
    return rows.map(VaultCard.fromMap).toList();
  }

  Future<VaultCard?> getCard(String id) async {
    final rows = await _database.query(
      'cards',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : VaultCard.fromMap(rows.first);
  }

  Future<void> saveCard(VaultCard card) async {
    await _database.transaction((txn) async {
      final updated = await txn.update(
        'cards',
        card.toMap(),
        where: 'id = ?',
        whereArgs: [card.id],
      );
      if (updated == 0) {
        await txn.insert('cards', card.toMap());
      }
    });
  }

  Future<void> deleteCard(String id) async {
    await _database.transaction((txn) async {
      await txn.update(
        'subscriptions',
        {'card_id': null},
        where: 'card_id = ?',
        whereArgs: [id],
      );
      await txn.delete('cards', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<List<DocumentScan>> getDocuments({bool includeBytes = false}) async {
    final rows = await _database.query(
      'documents',
      columns: includeBytes
          ? null
          : ['id', 'title', 'category', 'reference_number', 'created_at'],
      orderBy: 'created_at DESC',
    );
    return rows.map(DocumentScan.fromMap).toList();
  }

  Future<DocumentScan?> getDocument(String id) async {
    final rows = await _database.query(
      'documents',
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : DocumentScan.fromMap(rows.first);
  }

  Future<void> saveDocument(DocumentScan document) async {
    await _database.insert(
      'documents',
      document.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteDocument(String id) async {
    await _database.delete('documents', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Subscription>> getSubscriptions() async {
    final rows = await _database.query(
      'subscriptions',
      orderBy: 'next_billing_date ASC',
    );
    return rows.map(Subscription.fromMap).toList();
  }

  Future<void> saveSubscription(Subscription subscription) async {
    await _database.insert(
      'subscriptions',
      subscription.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteSubscription(String id) async {
    await _database.delete('subscriptions', where: 'id = ?', whereArgs: [id]);
  }

  Future<AppSettings> getSettings() async {
    final rows = await _database.query('settings', where: 'id = 1');
    return rows.isEmpty ? const AppSettings() : AppSettings.fromMap(rows.first);
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _database.insert(
      'settings',
      settings.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> replaceVault({
    required List<VaultCard> cards,
    required List<DocumentScan> documents,
    required List<Subscription> subscriptions,
    required AppSettings settings,
  }) async {
    await _database.transaction((txn) async {
      await txn.delete('documents');
      await txn.delete('subscriptions');
      await txn.delete('cards');
      for (final card in cards) {
        await txn.insert(
          'cards',
          card.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final document in documents) {
        await txn.insert(
          'documents',
          document.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final subscription in subscriptions) {
        await txn.insert(
          'subscriptions',
          subscription.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.insert(
        'settings',
        settings.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _database.close();
  }
}
