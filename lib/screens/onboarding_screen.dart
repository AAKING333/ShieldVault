import 'dart:async';

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../widgets/app_widgets.dart';
import 'onboarding_restore_screen.dart';

import 'package:shieldvault/app.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  final _secret = TextEditingController();
  final _confirmation = TextEditingController();
  bool _usePin = true;
  bool _obscure = true;
  bool _hasBiometrics = false;

  @override
  void initState() {
    super.initState();
    unawaited(_checkBiometrics());
  }

  Future<void> _checkBiometrics() async {
    try {
      final available = await LocalAuthentication().getAvailableBiometrics();
      if (mounted) setState(() => _hasBiometrics = available.isNotEmpty);
    } catch (_) {
      if (mounted) setState(() => _hasBiometrics = false);
    }
  }

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    final controller = VaultScope.of(context);
    try {
      await controller.createVault(secret: _secret.text, isPin: _usePin);
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          controller.errorMessage ?? 'Setup failed.',
          error: true,
        );
      }
    }
  }

  @override
  void dispose() {
    _secret.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    return AuthBackdrop(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const ShieldMark(size: 72),
              const SizedBox(height: 22),
              const Text(
                'ShieldVault',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Your identity, cards and renewals.\nEncrypted. Offline. Yours.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted, height: 1.5),
              ),
              const SizedBox(height: 28),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: true,
                    label: Text('Master PIN'),
                    icon: Icon(Icons.pin_outlined),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text('Password'),
                    icon: Icon(Icons.password_outlined),
                  ),
                ],
                selected: {_usePin},
                onSelectionChanged: (value) => setState(() {
                  _usePin = value.single;
                  _secret.clear();
                  _confirmation.clear();
                }),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _secret,
                obscureText: _obscure,
                keyboardType: _usePin
                    ? TextInputType.number
                    : TextInputType.visiblePassword,
                maxLength: _usePin ? 12 : 64,
                decoration: InputDecoration(
                  labelText: _usePin ? '6–12 digit PIN' : 'Master password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) {
                  final secret = value ?? '';
                  if (_usePin && !RegExp(r'^\d{6,12}$').hasMatch(secret)) {
                    return 'Enter 6 to 12 digits.';
                  }
                  if (!_usePin && secret.length < 10) {
                    return 'Use at least 10 characters.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _confirmation,
                obscureText: _obscure,
                keyboardType: _usePin
                    ? TextInputType.number
                    : TextInputType.visiblePassword,
                decoration: const InputDecoration(
                  labelText: 'Confirm credential',
                  prefixIcon: Icon(Icons.check_circle_outline),
                ),
                validator: (value) =>
                    value == _secret.text ? null : 'Credentials do not match.',
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.cyan.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.cyan.withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _hasBiometrics ? Icons.fingerprint : Icons.info_outline,
                      color: AppTheme.cyan,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _hasBiometrics
                            ? 'Biometric unlock is available on this device.'
                            : 'You can still unlock securely with your master credential.',
                        style: TextStyle(
                          color: AppTheme.muted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: controller.busy ? null : _create,
                child: controller.busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create encrypted vault'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: controller.busy
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const OnboardingRestoreScreen(),
                        ),
                      ),
                child: const Text('Restore an encrypted backup'),
              ),
              const SizedBox(height: 12),
              Text(
                'No account, cloud upload, ads or analytics. Losing your credential and backup password makes recovery impossible.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.hint,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
