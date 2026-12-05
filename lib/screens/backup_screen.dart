import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/backup_service.dart';
import '../widgets/app_widgets.dart';

import 'package:shieldvault/app.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _form = GlobalKey<FormState>();
  final _exportPassword = TextEditingController();
  final _exportConfirmation = TextEditingController();
  final _importPassword = TextEditingController();
  Uint8List? _importBytes;
  VaultBackup? _decrypted;
  bool _working = false;
  int _tab = 0;

  Future<void> _export() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _working = true);
    try {
      final controller = VaultScope.of(context);
      final repository = controller.repository;
      final backup = VaultBackup(
        createdAt: DateTime.now(),
        cards: await repository.getCards(),
        documents: await repository.getDocuments(includeBytes: true),
        subscriptions: await repository.getSubscriptions(),
        settings: controller.settings,
      );
      final bytes = await BackupCodec.encryptBackup(
        backup,
        _exportPassword.text,
      );
      final directory = await getTemporaryDirectory();
      final stamp = DateTime.now().toIso8601String().replaceAll(
        RegExp(r'[:.]'),
        '-',
      );
      final file = File('${directory.path}/ShieldVault-$stamp.svault');
      await file.writeAsBytes(bytes, flush: true);
      await controller.markBackupComplete();
      await Share.shareXFiles([
        XFile(
          file.path,
          mimeType: 'application/octet-stream',
          name: 'ShieldVault-$stamp.svault',
        ),
      ], subject: 'Encrypted ShieldVault backup');
      if (mounted) {
        showAppMessage(
          context,
          'Encrypted backup ready. Save it using the share sheet.',
        );
      }
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Backup export failed. Check available storage.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _pickBackup() async {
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
    final bytes = selected.bytes;
    if (bytes == null) return;
    setState(() {
      _importBytes = bytes;
      _decrypted = null;
    });
  }

  Future<void> _decrypt() async {
    if (_importBytes == null || _importPassword.text.length < 12) return;
    setState(() => _working = true);
    try {
      final backup = await BackupCodec.decryptBackup(
        _importBytes!,
        _importPassword.text,
      );
      if (mounted) setState(() => _decrypted = backup);
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Wrong backup password or unsupported backup file.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _restore() async {
    final backup = _decrypted;
    if (backup == null) return;
    final controller = VaultScope.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace current vault?'),
        content: Text(
          'This permanently replaces current cards, scans, subscriptions and settings with the backup from ${formatDate(backup.createdAt)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace vault'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() => _working = true);
    try {
      final warning = await controller.restoreBackup(backup);
      if (mounted) {
        showAppMessage(
          context,
          warning ?? 'Encrypted vault restored successfully.',
          error: warning != null,
        );
      }
    } catch (_) {
      if (mounted) {
        showAppMessage(
          context,
          'Restore failed. The current vault was not changed.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  void dispose() {
    _exportPassword.dispose();
    _exportConfirmation.dispose();
    _importPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = VaultScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & recovery')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.cyan.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppTheme.cyan.withValues(alpha: 0.2)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.enhanced_encryption_outlined,
                    color: AppTheme.cyan,
                    size: 34,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      'AES-256-GCM + Argon2id. Backup passwords are never stored. The file contains no master PIN or vault key.',
                      style: TextStyle(
                        color: AppTheme.muted,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Export')),
                ButtonSegment(value: 1, label: Text('Restore')),
              ],
              selected: {_tab},
              onSelectionChanged: (value) =>
                  setState(() => _tab = value.single),
            ),
            const SizedBox(height: 18),
            if (_tab == 0) ...[
              const SectionTitle('Create encrypted backup'),
              TextFormField(
                controller: _exportPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Backup password (12+ characters)',
                  prefixIcon: Icon(Icons.key_outlined),
                ),
                validator: (value) => (value ?? '').length >= 12
                    ? null
                    : 'Use at least 12 characters.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _exportConfirmation,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm backup password',
                ),
                validator: (value) => value == _exportPassword.text
                    ? null
                    : 'Passwords do not match.',
              ),
              const SizedBox(height: 18),
              ElevatedButton.icon(
                onPressed: _working ? null : _export,
                icon: _working
                    ? const CircularProgressIndicator()
                    : const Icon(Icons.ios_share_rounded),
                label: const Text('Encrypt & export backup'),
              ),
              const SizedBox(height: 12),
              Text(
                controller.settings.lastBackupAt == null
                    ? 'No previous export recorded.'
                    : 'Last export: ${formatDate(controller.settings.lastBackupAt!)}',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted, fontSize: 11),
              ),
              const SizedBox(height: 18),
              Text(
                'Use the Android share sheet to save the .svault file to Files, a secure cloud drive, or transfer it to another device. Only the encrypted file leaves the app.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.muted,
                  fontSize: 10,
                  height: 1.5,
                ),
              ),
            ] else ...[
              const SectionTitle('Restore encrypted backup'),
              GlassCard(
                child: Row(
                  children: [
                    Icon(Icons.folder_open_outlined, color: AppTheme.violet),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _importBytes == null
                            ? 'Choose a .svault file'
                            : 'Backup selected (${(_importBytes!.length / 1024).toStringAsFixed(1)} KB)',
                      ),
                    ),
                    TextButton(
                      onPressed: _pickBackup,
                      child: const Text('Browse'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _importPassword,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Backup password',
                  prefixIcon: Icon(Icons.key_outlined),
                ),
              ),
              const SizedBox(height: 14),
              if (_decrypted == null)
                OutlinedButton(
                  onPressed:
                      _importBytes == null ||
                          _importPassword.text.length < 12 ||
                          _working
                      ? null
                      : _decrypt,
                  child: _working
                      ? const CircularProgressIndicator()
                      : const Text('Decrypt & inspect'),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.cyan.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Verified backup',
                        style: TextStyle(
                          color: AppTheme.cyan,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${_decrypted!.cards.length} cards • ${_decrypted!.documents.length} scans • ${_decrypted!.subscriptions.length} subscriptions',
                      ),
                      Text(
                        'Created ${formatDate(_decrypted!.createdAt)}',
                        style: TextStyle(color: AppTheme.muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  onPressed: _working ? null : _restore,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.danger,
                  ),
                  child: const Text('Replace vault with backup'),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
