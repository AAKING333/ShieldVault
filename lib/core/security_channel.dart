import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

class SecurityChannel {
  SecurityChannel._();

  static final instance = SecurityChannel._();
  static const _methods = MethodChannel('shieldvault/security');
  static const _events = EventChannel('shieldvault/security_events');

  Future<void> configure({required bool blockCapture}) async {
    if (!Platform.isAndroid) return;
    try {
      await _methods
          .invokeMethod('configure', {'blockCapture': blockCapture})
          .timeout(const Duration(seconds: 5));
    } on MissingPluginException {
      // Non-Android hosts do not provide Android window security.
    }
  }

  Stream<Map<String, Object?>> events() {
    if (!Platform.isAndroid) return const Stream.empty();
    return _events.receiveBroadcastStream().map((event) {
      return Map<String, Object?>.from(event as Map);
    });
  }

  Future<Map<String, Object?>> capabilities() async {
    if (!Platform.isAndroid) {
      return {'android': false, 'captureCallback': false, 'secureFlag': false};
    }
    try {
      final result = await _methods
          .invokeMethod<Map<Object?, Object?>>('capabilities')
          .timeout(const Duration(seconds: 5));
      return Map<String, Object?>.from(result ?? const {});
    } on Exception {
      return {'android': true, 'captureCallback': false, 'secureFlag': true};
    }
  }

  Future<void> shareSecureDocument({
    required Uint8List bytes,
    required String name,
    String mimeType = 'image/jpeg',
  }) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('Memory-only sharing is Android-only.');
    }
    if (bytes.length > 32 * 1024 * 1024) {
      throw ArgumentError('Document exceeds the 32 MB sharing limit.');
    }
    final session = await _methods.invokeMethod<String>('beginSecureShare', {
      'name': name,
      'mimeType': mimeType,
    });
    if (session == null) throw StateError('Secure sharing did not start.');
    var completed = false;
    try {
      const chunkSize = 512 * 1024;
      for (var offset = 0; offset < bytes.length; offset += chunkSize) {
        final end = offset + chunkSize < bytes.length
            ? offset + chunkSize
            : bytes.length;
        await _methods.invokeMethod('appendSecureShare', {
          'session': session,
          'chunk': bytes.sublist(offset, end),
        });
      }
      await _methods.invokeMethod('finishSecureShare', {'session': session});
      completed = true;
    } finally {
      if (!completed) {
        await _methods.invokeMethod('cancelSecureShare', {'session': session});
      }
    }
  }
}
