import 'package:flutter/material.dart';

import '../widgets/app_widgets.dart';

import 'package:shieldvault/app.dart';

class UnlockScreen extends StatefulWidget {
  const UnlockScreen({super.key});

  @override
  State<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends State<UnlockScreen> {
  final _form = GlobalKey<FormState>();
  final _secret = TextEditingController();
  bool _obscure = true;

  Future<void> _unlock() async {
    if (!_form.currentState!.validate()) return;
    final controller = VaultScope.of(context);
    try {
      final success = await controller.unlockWithSecret(_secret.text);
      if (!success && mounted) {
        showAppMessage(
          context,
          controller.errorMessage ?? 'Unlock failed.',
          error: true,
        );
      }
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'The vault could not be opened.', error: true);
      }
    }
  }

  Future<void> _biometrics() async {
    final controller = VaultScope.of(context);
    try {
      final success = await controller.unlockWithBiometrics();
      if (!success && mounted) {
        showAppMessage(
          context,
          controller.errorMessage ?? 'Biometric unlock cancelled.',
          error: true,
        );
      }
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Biometric unlock is unavailable.',
          error: true,
        );
      }
    }
  }

  @override
  void dispose() {
    _secret.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    final isPin = controller.credentialKind != 'password';
    return AuthBackdrop(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ShieldMark(size: 80),
                  const SizedBox(height: 26),
                  const Text(
                    'Vault locked',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Authenticate to decrypt your local vault.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.muted),
                  ),
                  const SizedBox(height: 30),
                  TextFormField(
                    controller: _secret,
                    autofocus: true,
                    obscureText: _obscure,
                    keyboardType: isPin
                        ? TextInputType.number
                        : TextInputType.visiblePassword,
                    maxLength: isPin ? 12 : 64,
                    onFieldSubmitted: (_) => controller.busy ? null : _unlock(),
                    decoration: InputDecoration(
                      labelText: isPin ? 'Master PIN' : 'Master password',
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
                    validator: (value) =>
                        (value ?? '').isEmpty ? 'Enter your credential.' : null,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: controller.busy ? null : _unlock,
                    child: controller.busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Unlock ShieldVault'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: controller.busy ? null : _biometrics,
                    icon: Icon(Icons.fingerprint_rounded, color: AppTheme.cyan),
                    label: const Text('Use biometrics'),
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.offline_pin_outlined,
                        size: 15,
                        color: AppTheme.muted,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Offline authentication • AES-encrypted storage',
                        style: TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
