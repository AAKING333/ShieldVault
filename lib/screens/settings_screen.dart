import 'package:flutter/material.dart';

import '../controllers/vault_controller.dart';
import '../core/renewal_notifications.dart';
import '../widgets/app_widgets.dart';
import 'backup_screen.dart';
import 'help_chat_screen.dart';

import 'package:shieldvault/app.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _budget = TextEditingController();
  final _currency = TextEditingController();
  late final VaultController _controller;
  bool _ready = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      _controller = VaultScope.of(context);
      _budget.text = _controller.settings.monthlyBudget == 0
          ? ''
          : _controller.settings.monthlyBudget.toString();
      _currency.text = _controller.settings.currency;
      _ready = true;
    }
  }

  Future<void> _savePlanning() async {
    final budget = double.tryParse(_budget.text.trim()) ?? 0;
    final currency = _currency.text.trim().toUpperCase();
    if (budget < 0 || currency.length != 3) {
      showAppMessage(
        context,
        'Use a non-negative budget and a 3-letter currency code.',
        error: true,
      );
      return;
    }
    await _controller.saveSettings(
      _controller.settings.copyWith(monthlyBudget: budget, currency: currency),
    );
    if (mounted) showAppMessage(context, 'Planning settings saved.');
  }

  Future<void> _setNotifications(bool enabled) async {
    if (enabled &&
        !await RenewalNotificationService.instance.requestPermission()) {
      if (mounted) {
        showAppMessage(
          context,
          'Notification permission was not granted.',
          error: true,
        );
      }
      return;
    }
    await _controller.saveSettings(
      _controller.settings.copyWith(notificationsEnabled: enabled),
    );
  }

  Future<void> _testFingerprint() async {
    showAppMessage(context, 'Touch the fingerprint sensor to test…');
    final problem = await _controller.checkBiometricSetup();
    if (!mounted) return;
    showAppMessage(
      context,
      problem ?? 'Fingerprint works! You can unlock with it.',
      error: problem != null,
    );
  }

  Future<void> _changeCredential() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => _ChangeCredentialDialog(controller: _controller),
    );
    if (result == true && mounted) {
      showAppMessage(context, 'Master credential updated.');
    }
  }

  @override
  void dispose() {
    _budget.dispose();
    _currency.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final callback = _controller.capabilities['captureCallback'] == true;
    return Scaffold(
      appBar: AppBar(title: const Text('Security & settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
        children: [
          GlassCard(
            child: Row(
              children: [
                const ShieldMark(size: 52, glow: false),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ShieldVault 1.0',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Offline encrypted personal security manager',
                        style: TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                StatusPill('LOCAL', color: AppTheme.cyan),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Appearance'),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'App theme',
                  style: TextStyle(
                    color: AppTheme.muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'light',
                        label: Text('Light'),
                        icon: Icon(Icons.light_mode_outlined),
                      ),
                      ButtonSegment(
                        value: 'dark',
                        label: Text('Dark'),
                        icon: Icon(Icons.dark_mode_outlined),
                      ),
                      ButtonSegment(
                        value: 'system',
                        label: Text('Auto'),
                        icon: Icon(Icons.brightness_auto_outlined),
                      ),
                    ],
                    selected: {_controller.themeMode},
                    onSelectionChanged: (value) =>
                        _controller.setThemeMode(value.single),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Auto follows your phone\'s light/dark setting.',
                  style: TextStyle(color: AppTheme.hint, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Security'),
          GlassCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    Icons.screen_lock_portrait_outlined,
                    color: AppTheme.violet,
                  ),
                  title: const Text('Block screenshots & screen recording'),
                  subtitle: const Text(
                    'Android FLAG_SECURE on vault and scanner screens.',
                  ),
                  value: _controller.settings.captureProtection,
                  onChanged: (value) => _controller.saveSettings(
                    _controller.settings.copyWith(captureProtection: value),
                  ),
                ),
                const Divider(height: 18),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.timer_outlined, color: AppTheme.danger),
                  title: const Text('Screenshot intrusion lockout'),
                  subtitle: Text(
                    callback
                        ? 'Android 14+ detects device screenshots when capture blocking is off. Detection closes the session and enforces 2 minutes.'
                        : 'Capture is blocked where supported. Screenshot-attempt callbacks require Android 14 or newer.',
                  ),
                ),
                const Divider(height: 18),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.fingerprint_rounded,
                    color: AppTheme.cyan,
                  ),
                  title: const Text('Test fingerprint unlock'),
                  subtitle: const Text(
                    'Checks enrollment and runs a live fingerprint prompt.',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _testFingerprint,
                ),
                const Divider(height: 18),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.password_rounded, color: AppTheme.violet),
                  title: Text(
                    'Change master ${_controller.credentialKind == 'pin' ? 'PIN' : 'password'}',
                  ),
                  subtitle: const Text(
                    'Biometrics remain device-managed and optional.',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _changeCredential,
                ),
                const Divider(height: 18),
                DropdownButtonFormField<int>(
                  initialValue: _controller.settings.autoLockMinutes,
                  decoration: const InputDecoration(
                    labelText: 'Auto-lock after backgrounding',
                    prefixIcon: Icon(Icons.lock_clock_outlined),
                  ),
                  items: const [
                    DropdownMenuItem(value: 1, child: Text('1 minute')),
                    DropdownMenuItem(value: 2, child: Text('2 minutes')),
                    DropdownMenuItem(value: 5, child: Text('5 minutes')),
                    DropdownMenuItem(value: 15, child: Text('15 minutes')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      _controller.saveSettings(
                        _controller.settings.copyWith(autoLockMinutes: value),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Renewals & budget'),
          GlassCard(
            child: Column(
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Icon(
                    Icons.notifications_active_outlined,
                    color: AppTheme.warning,
                  ),
                  title: const Text('Local renewal notifications'),
                  subtitle: const Text(
                    'No server or internet connection required.',
                  ),
                  value: _controller.settings.notificationsEnabled,
                  onChanged: _setNotifications,
                ),
                const Divider(height: 18),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Reminder stages before expiry',
                    style: TextStyle(
                      color: AppTheme.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final days in const [60, 30, 14, 7, 3, 1])
                      FilterChip(
                        label: Text(days == 1 ? '24 hours' : '$days days'),
                        selected: _controller.settings.reminderDays.contains(
                          days,
                        ),
                        onSelected: (selected) {
                          final reminderDays = _controller.settings.reminderDays
                              .where((value) => value != days)
                              .toList();
                          if (selected) reminderDays.add(days);
                          reminderDays.sort((a, b) => b - a);
                          _controller.saveSettings(
                            _controller.settings.copyWith(
                              reminderDays: reminderDays,
                            ),
                          );
                        },
                      ),
                  ],
                ),
                const Divider(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _budget,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Monthly budget',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 96,
                      child: TextFormField(
                        controller: _currency,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 3,
                        decoration: const InputDecoration(
                          labelText: 'Currency',
                          counterText: '',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _savePlanning,
                  child: const Text('Save planning settings'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Recovery'),
          GlassCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.backup_outlined, color: AppTheme.cyan),
              title: const Text('Encrypted backup & restore'),
              subtitle: Text(
                _controller.settings.lastBackupAt == null
                    ? 'No backup recorded on this device'
                    : 'Last export: ${formatDate(_controller.settings.lastBackupAt!)}',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const BackupScreen())),
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Help'),
          GlassCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.support_agent_rounded, color: AppTheme.info),
              title: const Text('Help & guide (offline chat)'),
              subtitle: const Text(
                'Ask anything about the app — English ya Roman Urdu.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const HelpChatScreen())),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => _controller.lock(),
            icon: Icon(Icons.lock_outline_rounded, color: AppTheme.danger),
            label: Text(
              'Lock vault now',
              style: TextStyle(color: AppTheme.danger),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Encryption: SQLCipher local database • Android Keystore-backed secret storage • AES-256-GCM backups with Argon2id. Android Auto Backup is disabled.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted, fontSize: 9, height: 1.5),
          ),
        ],
      ),
    );
  }
}

class _ChangeCredentialDialog extends StatefulWidget {
  const _ChangeCredentialDialog({required this.controller});

  final VaultController controller;

  @override
  State<_ChangeCredentialDialog> createState() =>
      _ChangeCredentialDialogState();
}

class _ChangeCredentialDialogState extends State<_ChangeCredentialDialog> {
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  bool _pin = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pin = widget.controller.credentialKind != 'password';
  }

  Future<void> _save() async {
    if (_new.text != _confirm.text) {
      setState(() => _error = 'New credentials do not match.');
      return;
    }
    if (_pin && !RegExp(r'^\d{6,12}$').hasMatch(_new.text)) {
      setState(() => _error = 'PIN must contain 6 to 12 digits.');
      return;
    }
    if (!_pin && _new.text.length < 10) {
      setState(() => _error = 'Password must contain at least 10 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.controller.changeCredential(
        oldSecret: _old.text,
        newSecret: _new.text,
        isPin: _pin,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not update the credential. Check the current one.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change master credential'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('PIN')),
                ButtonSegment(value: false, label: Text('Password')),
              ],
              selected: {_pin},
              onSelectionChanged: _busy
                  ? null
                  : (value) => setState(() => _pin = value.single),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _old,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Current credential',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _new,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New credential'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirm new credential',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(color: AppTheme.danger, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _busy ? null : _save,
          child: const Text('Update'),
        ),
      ],
    );
  }
}
