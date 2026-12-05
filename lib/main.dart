import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'controllers/vault_controller.dart';
import 'core/renewal_notifications.dart';
import 'core/security_channel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = VaultController();
  runApp(ShieldVaultApp(controller: controller));
  unawaited(
    RenewalNotificationService.instance.initialize().catchError((Object _) {}),
  );
  unawaited(
    SecurityChannel.instance.configure(blockCapture: true).catchError((
      Object _,
    ) {
      // The native application applies FLAG_SECURE before the first activity.
    }),
  );
  await controller.bootstrap();
}
