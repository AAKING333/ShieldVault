import 'dart:io';
import 'dart:typed_data';

import 'package:cunning_document_scanner/cunning_document_scanner.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:shieldvault/app.dart';

import '../data/models.dart';
import '../widgets/app_widgets.dart';

class DocumentScanScreen extends StatefulWidget {
  const DocumentScanScreen({super.key});

  @override
  State<DocumentScanScreen> createState() => _DocumentScanScreenState();
}

class _DocumentScanScreenState extends State<DocumentScanScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _reference = TextEditingController();
  DocumentCategory _category = DocumentCategory.identity;
  bool _scanning = false;
  String? _error;

  Future<void> _scan() async {
    if (!_form.currentState!.validate() || _scanning) return;
    final controller = VaultScope.of(context);
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      final result = await CunningDocumentScanner.scanDocuments(
        noOfPages: 5,
        scannerSource: ScannerSource.cameraAndGallery,
        output: ScanOutput.images,
      );
      if (result == null || result.images.isEmpty || !mounted) return;
      for (var index = 0; index < result.images.length; index++) {
        final file = File(result.images[index]);
        var bytes = await file.readAsBytes();
        final decoded = img.decodeImage(bytes);
        if (decoded != null) {
          final resized = decoded.width > 2200
              ? img.copyResize(decoded, width: 2200)
              : decoded;
          bytes = img.encodeJpg(resized, quality: 85);
        }
        final encryptedPayload = Uint8List.fromList(bytes);
        final suffix = result.images.length == 1 ? '' : ' • Page ${index + 1}';
        await controller.saveDocument(
          DocumentScan.newDocument(
            title: '${_title.text.trim()}$suffix',
            category: _category,
            referenceNumber: _reference.text.trim().isEmpty
                ? null
                : _reference.text.trim(),
            imageBytes: encryptedPayload,
          ),
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on CunningDocumentScannerException catch (exception) {
      if (mounted) {
        setState(
          () => _error = exception.code == 'PERMISSION_DENIED'
              ? 'Camera permission is required to scan.'
              : 'The scanner could not complete this scan.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'The scan could not be encrypted and saved.');
      }
    } finally {
      try {
        await CunningDocumentScanner.cleanCache();
      } catch (_) {
        // The encrypted vault remains valid even if temporary scanner cleanup fails.
      }
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan to encrypted vault')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.cyan.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.cyan.withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.document_scanner_outlined,
                    size: 52,
                    color: AppTheme.cyan,
                  ),
                  SizedBox(height: 14),
                  Text(
                    'Private camera scanner',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 7),
                  Text(
                    'Capture, crop and import up to 5 pages. Each image is compressed and written only to the encrypted database; scanner cache files are removed afterward.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppTheme.muted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _title,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Document title'),
              validator: (value) =>
                  (value ?? '').trim().isEmpty ? 'Enter a title.' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<DocumentCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: DocumentCategory.values
                  .map(
                    (category) => DropdownMenuItem(
                      value: category,
                      child: Text(category.name.toUpperCase()),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(
                () => _category = value ?? DocumentCategory.identity,
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reference,
              maxLength: 32,
              decoration: const InputDecoration(
                labelText: 'Reference number (optional)',
                counterText: '',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: AppTheme.danger)),
            ],
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _scanning ? null : _scan,
              icon: _scanning
                  ? const SizedBox(
                      height: 19,
                      width: 19,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera_alt_outlined),
              label: Text(_scanning ? 'Encrypting scan…' : 'Open scanner'),
            ),
          ],
        ),
      ),
    );
  }
}
