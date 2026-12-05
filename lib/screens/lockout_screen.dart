import 'package:flutter/material.dart';

import '../widgets/app_widgets.dart';

import 'package:shieldvault/app.dart';

class LockoutScreen extends StatelessWidget {
  const LockoutScreen({super.key});

  String _countdown(Duration duration) {
    final seconds = duration.inSeconds;
    return '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    return AuthBackdrop(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: AppTheme.danger.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.danger.withValues(alpha: 0.35),
                    width: 2,
                  ),
                ),
                child: Icon(
                  Icons.gpp_bad_rounded,
                  size: 48,
                  color: AppTheme.danger,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Security lockout',
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                controller.lockReason,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted, height: 1.4),
              ),
              const SizedBox(height: 26),
              Text(
                _countdown(controller.cooldownRemaining),
                style: TextStyle(
                  color: AppTheme.danger,
                  fontSize: 48,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'The session is closed. Re-authentication is disabled until the timer ends.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted, fontSize: 12),
              ),
              const SizedBox(height: 24),
              LinearProgressIndicator(
                color: AppTheme.danger,
                backgroundColor: AppTheme.surfaceRaised,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
