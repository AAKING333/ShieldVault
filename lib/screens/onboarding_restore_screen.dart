import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/backup_service.dart';
import '../widgets/app_widgets.dart';

import 'package:shieldvault/app.dart';

class OnboardingRestoreScreen extends StatefulWidget {
  const OnboardingRestoreScreen({super.key});

  @override
  State<OnboardingRestoreScreen> createState() =>
      _OnboardingRestoreScreenState();
}

class _OnboardingRestoreScreenState extends State<OnboardingRestoreScreen> {
  final _backupForm = GlobalKey<FormState>();
  final _credentialForm = GlobalKey<FormState>();
  final _backupPassword = TextEditingController();
  final _newSecret = TextEditingController();
  final _confirmation = TextEditingController();
  Uint8List? _fileBytes;
  String? _fileName;
  VaultBackup? _backup;
  bool _decrypting = false;
  bool _usePin = true;

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['svault'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final selected = result.files.single;
    if (selected.size > BackupCodec.maxFileBytes) {
      if (mounted) {
        showAppMessage(
          context,
          'Backup exceeds the 64 MB safety limit.',
          error: true,
        );
      }
      return;
    }
    setState(() {
      _fileBytes = selected.bytes;
      _fileName = selected.name;
      _backup = null;
    });
  }

  Future<void> _decrypt() async {
    if (!_backupForm.currentState!.validate() || _fileBytes == null) return;
    setState(() => _decrypting = true);
    try {
      final backup = await BackupCodec.decryptBackup(
        _fileBytes!,
        _backupPassword.text,
      );
      if (!mounted) return;
      setState(() => _backup = backup);
      _backupPassword.clear();
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Wrong password or invalid backup file.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _decrypting = false);
    }
  }

  Future<void> _restore() async {
    if (!_credentialForm.currentState!.validate() || _backup == null) return;
    final controller = VaultScope.of(context);
    try {
      await controller.createVault(
        secret: _newSecret.text,
        isPin: _usePin,
        restore: _backup,
      );
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          controller.errorMessage ?? 'Restore failed.',
          error: true,
        );
      }
    }
  }

  @override
  void dispose() {
    _backupPassword.dispose();
    _newSecret.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Restore encrypted backup')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GlassCard(
                child: Row(
                  children: [
                    Icon(Icons.restore_rounded, color: AppTheme.cyan, size: 30),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        _fileName ?? 'Choose a .svault backup',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(
                      onPressed: _pickFile,
                      child: const Text('Browse'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_backup == null)
                Form(
                  key: _backupForm,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _backupPassword,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Backup password',
                          prefixIcon: Icon(Icons.key_outlined),
                        ),
                        validator: (value) => (value ?? '').length < 12
                            ? 'Enter the backup password.'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: _fileBytes == null || _decrypting
                            ? null
                            : _decrypt,
                        child: _decrypting
                            ? const CircularProgressIndicator()
                            : const Text('Decrypt and verify'),
                      ),
                    ],
                  ),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.cyan.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.cyan.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Backup verified',
                        style: TextStyle(
                          color: AppTheme.cyan,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_backup!.cards.length} cards • ${_backup!.documents.length} documents • ${_backup!.subscriptions.length} subscriptions',
                      ),
                      Text(
                        'Created ${formatDate(_backup!.createdAt)}',
                        style: TextStyle(color: AppTheme.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Set a new master credential',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Form(
                  key: _credentialForm,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: true, label: Text('PIN')),
                          ButtonSegment(value: false, label: Text('Password')),
                        ],
                        selected: {_usePin},
                        onSelectionChanged: (value) =>
                            setState(() => _usePin = value.single),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _newSecret,
                        obscureText: true,
                        keyboardType: _usePin
                            ? TextInputType.number
                            : TextInputType.visiblePassword,
                        decoration: InputDecoration(
                          labelText: _usePin
                              ? 'New 6–12 digit PIN'
                              : 'New master password',
                        ),
                        validator: (value) {
                          final secret = value ?? '';
                          return _usePin
                              ? RegExp(r'^\d{6,12}$').hasMatch(secret)
                                    ? null
                                    : 'Enter 6 to 12 digits.'
                              : secret.length >= 10
                              ? null
                              : 'Use at least 10 characters.';
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _confirmation,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Confirm new credential',
                        ),
                        validator: (value) => value == _newSecret.text
                            ? null
                            : 'Credentials do not match.',
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: controller.busy ? null : _restore,
                        child: const Text('Restore into encrypted vault'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
