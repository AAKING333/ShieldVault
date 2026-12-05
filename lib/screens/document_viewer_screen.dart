import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../controllers/vault_controller.dart';
import '../core/security_channel.dart';
import '../data/models.dart';
import '../widgets/app_widgets.dart';
import '../widgets/sensitive_value.dart';

import 'package:shieldvault/app.dart';

class DocumentViewerScreen extends StatefulWidget {
  const DocumentViewerScreen({super.key, required this.documentId});

  final String documentId;

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen> {
  late final VaultController _controller;
  DocumentScan? _document;
  Uint8List? _imageBytes;
  Timer? _viewTimer;
  bool _loading = false;
  bool _verified = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_ready) {
      _controller = VaultScope.of(context);
      _loadMetadata();
      _ready = true;
    }
  }

  bool _ready = false;

  Future<void> _loadMetadata() async {
    _document = await _controller.repository.getDocument(widget.documentId);
    if (mounted) setState(() {});
  }

  Future<void> _reveal() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final biometric = await _controller.verifySensitiveAccess(
        'Verify your identity to decrypt this document.',
      );
      if (biometric) {
        await _loadImage();
        return;
      }
      final credential = await _credentialDialog();
      if (credential == null) return;
      final valid = await _controller.verifySensitiveCredential(credential);
      if (!valid) {
        if (mounted) {
          showAppMessage(
            context,
            'Credential verification failed.',
            error: true,
          );
        }
        return;
      }
      await _loadImage();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<String?> _credentialDialog() => showDialog<String>(
    context: context,
    builder: (context) {
      final secret = TextEditingController();
      return AlertDialog(
        title: const Text('Verify with master credential'),
        content: TextField(
          controller: secret,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(
            labelText: _controller.credentialKind == 'pin'
                ? 'Master PIN'
                : 'Master password',
          ),
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, secret.text),
            child: const Text('Verify'),
          ),
        ],
      );
    },
  );

  Future<void> _loadImage() async {
    final document = await _controller.repository.getDocument(
      widget.documentId,
    );
    final bytes = document?.imageBytes;
    if (bytes == null) {
      if (mounted) {
        showAppMessage(
          context,
          'Encrypted image payload is unavailable.',
          error: true,
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _document = document;
      _imageBytes = bytes;
      _verified = true;
    });
    _viewTimer?.cancel();
    _viewTimer = Timer(const Duration(seconds: 30), () {
      if (mounted) setState(() => _imageBytes = null);
    });
  }

  Future<void> _share() async {
    final bytes = _imageBytes;
    final document = _document;
    if (bytes == null || document == null) return;
    try {
      final biometric = await _controller.verifySensitiveAccess(
        'Verify again before sharing this document.',
      );
      if (!biometric) {
        final credential = await _credentialDialog();
        if (credential == null ||
            !await _controller.verifySensitiveCredential(credential)) {
          if (mounted) {
            showAppMessage(
              context,
              'Sharing requires fresh verification.',
              error: true,
            );
          }
          return;
        }
      }
      await SecurityChannel.instance.shareSecureDocument(
        bytes: bytes,
        name:
            '${document.title.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '_')}.jpg',
      );
    } catch (_) {
      if (mounted) {
        showAppMessage(context, 'Secure sharing is unavailable.', error: true);
      }
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete encrypted scan?'),
        content: const Text(
          'This document image and its reference number will be permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _controller.deleteDocument(widget.documentId);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _viewTimer?.cancel();
    _imageBytes = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final document = _document;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Protected document'),
        actions: [
          IconButton(
            onPressed: _delete,
            icon: Icon(Icons.delete_outline_rounded, color: AppTheme.danger),
          ),
        ],
      ),
      body: document == null
          ? Center(child: CircularProgressIndicator(color: AppTheme.violet))
          : ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
              children: [
                Row(
                  children: [
                    const ShieldMark(size: 48, glow: false),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            document.title,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${document.category.name.toUpperCase()} • ${formatDate(document.createdAt)}',
                            style: TextStyle(
                              color: AppTheme.muted,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (document.referenceNumber != null &&
                    document.referenceNumber!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SensitiveValue(
                    label: 'Reference number',
                    value: document.referenceNumber!,
                  ),
                ],
                const SizedBox(height: 18),
                if (_imageBytes != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      color: Colors.white,
                      height: 430,
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 5,
                        child: Image.memory(_imageBytes!, fit: BoxFit.contain),
                      ),
                    ),
                  )
                else
                  Container(
                    height: 360,
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _verified
                              ? Icons.visibility_off_outlined
                              : Icons.lock_outline_rounded,
                          size: 58,
                          color: AppTheme.violet,
                        ),
                        const SizedBox(height: 18),
                        Text(
                          _verified
                              ? 'Document auto-hidden'
                              : 'Image remains encrypted',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 30),
                          child: Text(
                            'Fresh biometric or master-credential verification is required before the image is loaded.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppTheme.muted,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: _loading ? null : _reveal,
                          icon: _loading
                              ? const CircularProgressIndicator()
                              : const Icon(Icons.fingerprint_rounded),
                          label: Text(
                            _loading ? 'Verifying…' : 'Verify and view',
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 14),
                if (_imageBytes != null)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => setState(() => _imageBytes = null),
                          icon: const Icon(Icons.visibility_off_outlined),
                          label: const Text('Hide image'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _share,
                          icon: Icon(
                            Icons.ios_share_rounded,
                            color: AppTheme.cyan,
                          ),
                          label: const Text('Secure share'),
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                Text(
                  'The decrypted image is held in memory only and auto-hides after 30 seconds. Secure sharing uses an expiring in-memory Android content URI, never a plaintext file.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.muted,
                    fontSize: 10,
                    height: 1.4,
                  ),
                ),
              ],
            ),
    );
  }
}
