import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/models.dart';

class RenewalNotificationService {
  RenewalNotificationService._();

  static final instance = RenewalNotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;

  Future<void> initialize() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    tz_data.initializeTimeZones();
    try {
      final name = await FlutterTimezone.getLocalTimezone().timeout(
        const Duration(seconds: 5),
      );
      tz.setLocalLocation(tz.getLocation(name));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> requestPermission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> refresh(List<VaultCard> cards, AppSettings settings) async {
    await initialize();
    await _plugin.cancelAll();
    if (!settings.notificationsEnabled) return;
    final now = DateTime.now();
    final leadTimes = settings.reminderDays.toSet().toList()
      ..sort((a, b) => b - a);
    for (final card in cards) {
      if (card.kind != CardKind.official || card.status != CardStatus.active) {
        continue;
      }
      final expiry = card.expiryDate;
      if (expiry == null || !expiry.isAfter(now)) continue;
      for (final days in leadTimes) {
        final scheduled = expiry.subtract(Duration(days: days));
        if (!scheduled.isAfter(now)) continue;
        final remaining = days;
        final checklist = card.checklist.isEmpty
            ? 'Open ShieldVault to review your renewal checklist.'
            : '${card.checklist.length} checklist items are ready in ShieldVault.';
        await _plugin.zonedSchedule(
          _notificationId(card.id, days),
          '${card.name} renewal',
          'Expires in $remaining days. $checklist',
          tz.TZDateTime.from(scheduled, tz.local),
          NotificationDetails(
            android: AndroidNotificationDetails(
              'official_renewals',
              'Official card renewals',
              channelDescription:
                  'Configurable reminders before official documents expire.',
              importance: Importance.high,
              priority: Priority.high,
              visibility: NotificationVisibility.secret,
              styleInformation: BigTextStyleInformation(
                'Expires in $remaining days. $checklist',
                contentTitle: '${card.name} renewal',
              ),
            ),
            iOS: const DarwinNotificationDetails(
              interruptionLevel: InterruptionLevel.timeSensitive,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: card.id,
        );
      }
    }
  }

  static int _notificationId(String cardId, int days) {
    var value = 17;
    for (final unit in '$cardId:$days'.codeUnits) {
      value = (value * 31 + unit) & 0x7fffffff;
    }
    return value == 0 ? 1 : value;
  }
}
