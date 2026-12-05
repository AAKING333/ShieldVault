import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_widgets.dart';

class SensitiveValue extends StatefulWidget {
  const SensitiveValue({
    super.key,
    required this.label,
    required this.value,
    this.masked,
  });

  final String label;
  final String value;
  final String? masked;

  @override
  State<SensitiveValue> createState() => _SensitiveValueState();
}

class _SensitiveValueState extends State<SensitiveValue> {
  bool _revealed = false;
  Timer? _revealTimer;
  Timer? _clipboardTimer;
  String? _copiedValue;

  String get _displayValue {
    if (_revealed) return widget.value;
    final digits = widget.value.replaceAll(RegExp(r'\s+'), '');
    if (digits.length <= 4) return '••••';
    return widget.masked ??
        '•••• •••• •••• ${digits.substring(digits.length - 4)}';
  }

  void _reveal() {
    _revealTimer?.cancel();
    setState(() => _revealed = true);
    _revealTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => _revealed = false);
    });
  }

  void _hide() {
    _revealTimer?.cancel();
    if (mounted) setState(() => _revealed = false);
  }

  Future<void> _copy() async {
    final value = widget.value;
    await Clipboard.setData(ClipboardData(text: value));
    _clipboardTimer?.cancel();
    _copiedValue = value;
    if (mounted) {
      showAppMessage(
        context,
        'Copied. Clipboard clears automatically in 10 seconds.',
      );
    }
    _clipboardTimer = Timer(const Duration(seconds: 10), _clearCopiedValue);
  }

  Future<void> _clearCopiedValue() async {
    final copiedValue = _copiedValue;
    if (copiedValue == null) return;
    try {
      final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipboard?.text == copiedValue) {
        await Clipboard.setData(const ClipboardData(text: ''));
      }
    } catch (_) {
      return;
    } finally {
      _copiedValue = null;
    }
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _clipboardTimer?.cancel();
    if (_copiedValue != null) unawaited(_clearCopiedValue());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: TextStyle(color: AppTheme.muted, fontSize: 12),
                ),
              ),
              IconButton(
                tooltip: 'Copy for 10 seconds',
                onPressed: _copy,
                icon: Icon(Icons.copy_rounded, size: 19, color: AppTheme.cyan),
              ),
            ],
          ),
          GestureDetector(
            onLongPressStart: (_) => _reveal(),
            onLongPressEnd: (_) => _hide(),
            onLongPressCancel: _hide,
            child: SizedBox(
              width: double.infinity,
              child: Text(
                _displayValue,
                style: TextStyle(
                  color: _revealed ? AppTheme.text : AppTheme.muted,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: _revealed ? 0.6 : 1.2,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Press and hold to reveal. Auto-hides after 10 seconds.',
            style: TextStyle(color: AppTheme.hint, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
