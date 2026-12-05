import 'dart:convert';
import 'dart:typed_data';

import 'package:uuid/uuid.dart';

enum CardKind { official, payment }

enum CardStatus { active, blocked, replaced }

enum BillingCycle { weekly, monthly, quarterly, yearly }

enum SubscriptionStatus { active, paused, cancelled }

enum DocumentCategory { identity, education, license, travel, financial, other }

class VaultCard {
  VaultCard({
    required this.id,
    required this.name,
    required this.kind,
    required this.number,
    required this.createdAt,
    this.issuer,
    this.holderName,
    this.expiryMonth,
    this.expiryYear,
    this.notes,
    this.colorValue = 0xFF7C5CFC,
    this.status = CardStatus.active,
    List<String>? checklist,
  }) : checklist = checklist ?? const [];

  final String id;
  final String name;
  final CardKind kind;
  final String number;
  final String? issuer;
  final String? holderName;
  final int? expiryMonth;
  final int? expiryYear;
  final String? notes;
  final int colorValue;
  final CardStatus status;
  final List<String> checklist;
  final DateTime createdAt;

  String get last4 =>
      number.length >= 4 ? number.substring(number.length - 4) : '----';
  String get maskedNumber => _maskNumber(number);

  DateTime? get expiryDate {
    final month = expiryMonth;
    final year = expiryYear;
    if (month == null || year == null) return null;
    return DateTime(year, month + 1, 0, 23, 59, 59);
  }

  factory VaultCard.newCard({
    required String name,
    required CardKind kind,
    required String number,
    String? issuer,
    String? holderName,
    int? expiryMonth,
    int? expiryYear,
    String? notes,
    int colorValue = 0xFF7C5CFC,
    CardStatus status = CardStatus.active,
    List<String>? checklist,
  }) => VaultCard(
    id: const Uuid().v4(),
    name: name,
    kind: kind,
    number: number,
    issuer: issuer,
    holderName: holderName,
    expiryMonth: expiryMonth,
    expiryYear: expiryYear,
    notes: notes,
    colorValue: colorValue,
    status: status,
    checklist: checklist,
    createdAt: DateTime.now(),
  );

  factory VaultCard.fromMap(Map<String, Object?> map) => VaultCard(
    id: map['id'] as String,
    name: map['name'] as String,
    kind: CardKind.values.firstWhere((value) => value.name == map['kind']),
    number: map['number'] as String,
    issuer: map['issuer'] as String?,
    holderName: map['holder_name'] as String?,
    expiryMonth: map['expiry_month'] as int?,
    expiryYear: map['expiry_year'] as int?,
    notes: map['notes'] as String?,
    colorValue: (map['color'] as int?) ?? 0xFF7C5CFC,
    status: CardStatus.values.firstWhere(
      (value) => value.name == (map['status'] ?? 'active'),
    ),
    checklist: (jsonDecode(map['checklist'] as String? ?? '[]') as List)
        .cast<String>(),
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    'number': number,
    'issuer': issuer,
    'holder_name': holderName,
    'expiry_month': expiryMonth,
    'expiry_year': expiryYear,
    'notes': notes,
    'color': colorValue,
    'status': status.name,
    'checklist': jsonEncode(checklist),
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  VaultCard copyWith({
    String? name,
    String? number,
    String? issuer,
    String? holderName,
    int? expiryMonth,
    int? expiryYear,
    String? notes,
    int? colorValue,
    CardStatus? status,
    List<String>? checklist,
  }) => VaultCard(
    id: id,
    name: name ?? this.name,
    kind: kind,
    number: number ?? this.number,
    issuer: issuer ?? this.issuer,
    holderName: holderName ?? this.holderName,
    expiryMonth: expiryMonth ?? this.expiryMonth,
    expiryYear: expiryYear ?? this.expiryYear,
    notes: notes ?? this.notes,
    colorValue: colorValue ?? this.colorValue,
    status: status ?? this.status,
    checklist: checklist ?? this.checklist,
    createdAt: createdAt,
  );
}

class DocumentScan {
  DocumentScan({
    required this.id,
    required this.title,
    required this.category,
    required this.createdAt,
    this.referenceNumber,
    this.imageBytes,
  });

  final String id;
  final String title;
  final DocumentCategory category;
  final String? referenceNumber;
  final Uint8List? imageBytes;
  final DateTime createdAt;

  factory DocumentScan.newDocument({
    required String title,
    required DocumentCategory category,
    String? referenceNumber,
    required Uint8List imageBytes,
  }) => DocumentScan(
    id: const Uuid().v4(),
    title: title,
    category: category,
    referenceNumber: referenceNumber,
    imageBytes: imageBytes,
    createdAt: DateTime.now(),
  );

  factory DocumentScan.fromMap(Map<String, Object?> map) {
    final bytes = map['image_bytes'] as Uint8List?;
    return DocumentScan(
      id: map['id'] as String,
      title: map['title'] as String,
      category: DocumentCategory.values.firstWhere(
        (value) => value.name == map['category'],
      ),
      referenceNumber: map['reference_number'] as String?,
      imageBytes: bytes == null ? null : Uint8List.fromList(bytes),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'title': title,
    'category': category.name,
    'reference_number': referenceNumber,
    'image_bytes': imageBytes,
    'created_at': createdAt.millisecondsSinceEpoch,
  };
}

class Subscription {
  Subscription({
    required this.id,
    required this.name,
    required this.category,
    required this.amount,
    required this.cycle,
    required this.nextBillingDate,
    required this.createdAt,
    this.cardId,
    this.status = SubscriptionStatus.active,
    this.notes,
  });

  final String id;
  final String name;
  final String category;
  final double amount;
  final BillingCycle cycle;
  final DateTime nextBillingDate;
  final String? cardId;
  final SubscriptionStatus status;
  final String? notes;
  final DateTime createdAt;

  factory Subscription.newSubscription({
    required String name,
    required String category,
    required double amount,
    required BillingCycle cycle,
    required DateTime nextBillingDate,
    String? cardId,
    SubscriptionStatus status = SubscriptionStatus.active,
    String? notes,
  }) => Subscription(
    id: const Uuid().v4(),
    name: name,
    category: category,
    amount: amount,
    cycle: cycle,
    nextBillingDate: nextBillingDate,
    cardId: cardId,
    status: status,
    notes: notes,
    createdAt: DateTime.now(),
  );

  factory Subscription.fromMap(Map<String, Object?> map) => Subscription(
    id: map['id'] as String,
    name: map['name'] as String,
    category: map['category'] as String,
    amount: (map['amount'] as num).toDouble(),
    cycle: BillingCycle.values.firstWhere(
      (value) => value.name == map['cycle'],
    ),
    nextBillingDate: DateTime.fromMillisecondsSinceEpoch(
      map['next_billing_date'] as int,
    ),
    cardId: map['card_id'] as String?,
    status: SubscriptionStatus.values.firstWhere(
      (value) => value.name == (map['status'] ?? 'active'),
    ),
    notes: map['notes'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
  );

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'category': category,
    'amount': amount,
    'cycle': cycle.name,
    'next_billing_date': nextBillingDate.millisecondsSinceEpoch,
    'card_id': cardId,
    'status': status.name,
    'notes': notes,
    'created_at': createdAt.millisecondsSinceEpoch,
  };

  Subscription copyWith({
    String? name,
    String? category,
    double? amount,
    BillingCycle? cycle,
    DateTime? nextBillingDate,
    String? cardId,
    bool clearCard = false,
    SubscriptionStatus? status,
    String? notes,
  }) => Subscription(
    id: id,
    name: name ?? this.name,
    category: category ?? this.category,
    amount: amount ?? this.amount,
    cycle: cycle ?? this.cycle,
    nextBillingDate: nextBillingDate ?? this.nextBillingDate,
    cardId: clearCard ? null : (cardId ?? this.cardId),
    status: status ?? this.status,
    notes: notes ?? this.notes,
    createdAt: createdAt,
  );
}

class AppSettings {
  const AppSettings({
    this.notificationsEnabled = true,
    this.reminderDays = const [30, 7, 1],
    this.autoLockMinutes = 5,
    this.captureProtection = true,
    this.monthlyBudget = 0,
    this.currency = 'PKR',
    this.lastBackupAt,
  });

  final bool notificationsEnabled;
  final List<int> reminderDays;
  final int autoLockMinutes;
  final bool captureProtection;
  final double monthlyBudget;
  final String currency;
  final DateTime? lastBackupAt;

  factory AppSettings.fromMap(Map<String, Object?> map) => AppSettings(
    notificationsEnabled: (map['notifications_enabled'] as int? ?? 1) == 1,
    reminderDays: (jsonDecode(
      map['reminder_days'] as String? ?? '[30,7,1]',
    ) as List).map((value) => value as int).toList(),
    autoLockMinutes: map['auto_lock_minutes'] as int? ?? 5,
    captureProtection: (map['capture_protection'] as int? ?? 1) == 1,
    monthlyBudget: (map['monthly_budget'] as num? ?? 0).toDouble(),
    currency: map['currency'] as String? ?? 'PKR',
    lastBackupAt: map['last_backup_at'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(map['last_backup_at'] as int),
  );

  Map<String, Object?> toMap() => {
    'id': 1,
    'notifications_enabled': notificationsEnabled ? 1 : 0,
    'reminder_days': jsonEncode(reminderDays),
    'auto_lock_minutes': autoLockMinutes,
    'capture_protection': captureProtection ? 1 : 0,
    'monthly_budget': monthlyBudget,
    'currency': currency,
    'last_backup_at': lastBackupAt?.millisecondsSinceEpoch,
  };

  AppSettings copyWith({
    bool? notificationsEnabled,
    List<int>? reminderDays,
    int? autoLockMinutes,
    bool? captureProtection,
    double? monthlyBudget,
    String? currency,
    DateTime? lastBackupAt,
  }) => AppSettings(
    notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
    reminderDays: reminderDays ?? this.reminderDays,
    autoLockMinutes: autoLockMinutes ?? this.autoLockMinutes,
    captureProtection: captureProtection ?? this.captureProtection,
    monthlyBudget: monthlyBudget ?? this.monthlyBudget,
    currency: currency ?? this.currency,
    lastBackupAt: lastBackupAt ?? this.lastBackupAt,
  );
}

String _maskNumber(String number) {
  final digits = number.replaceAll(RegExp(r'\s+'), '');
  if (digits.length <= 4) return '•••• $digits';
  final last = digits.substring(digits.length - 4);
  final groups = <String>[];
  for (var i = 0; i < 12; i += 4) {
    groups.add('••••');
  }
  groups.add(last);
  return groups.join(' ');
}
