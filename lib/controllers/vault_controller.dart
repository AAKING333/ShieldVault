import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter/widgets.dart';
import 'package:local_auth/error_codes.dart' as local_auth_errors;
import 'package:local_auth/local_auth.dart';

import '../core/auth_store.dart';
import '../core/renewal_notifications.dart';
import '../core/security_channel.dart';
import '../data/backup_service.dart';
import '../data/models.dart';
import '../data/vault_repository.dart';

class VaultController extends ChangeNotifier with WidgetsBindingObserver {
  VaultController({
    AuthStore? authStore,
    RenewalNotificationService? notifications,
    SecurityChannel? security,
    LocalAuthentication? localAuthentication,
  }) : _authStore = authStore ?? AuthStore(),
       _notifications = notifications ?? RenewalNotificationService.instance,
       _security = security ?? SecurityChannel.instance,
       _localAuthentication = localAuthentication ?? LocalAuthentication();

  final AuthStore _authStore;
  final RenewalNotificationService _notifications;
  final SecurityChannel _security;
  final LocalAuthentication _localAuthentication;
  StreamSubscription<Map<String, Object?>>? _securitySubscription;
  Timer? _lockoutTicker;
  DateTime? _backgroundedAt;
  int _failedAttempts = 0;

  bool bootstrapped = false;
  bool initialized = false;
  bool authenticated = false;
  bool busy = false;
  String? errorMessage;
  String? credentialKind;
  DateTime? lockedUntil;
  String lockReason = 'Vault locked';
  int captureAttempts = 0;
  String themeMode = 'system';
  int shellIndex = 0;
  AppSettings settings = const AppSettings();
  Map<String, Object?> capabilities = const {};
  VaultRepository? _repository;

  VaultRepository get repository {
    final repository = _repository;
    if (!authenticated || repository == null) {
      throw StateError('The encrypted vault is locked.');
    }
    return repository;
  }

  bool get isCoolingDown =>
      lockedUntil != null && lockedUntil!.isAfter(DateTime.now());

  Future<void> bootstrap() async {
    WidgetsBinding.instance.addObserver(this);
    _securitySubscription = _security.events().listen((event) {
      if (event['type'] == 'screenshot' && authenticated) {
        captureAttempts++;
        lock(
          cooldown: true,
          reason: 'Screenshot attempt detected. ShieldVault locked the vault.',
        );
      }
    });
    initialized = await _authStore.isInitialized();
    try {
      themeMode = await _authStore.themeMode();
    } catch (_) {
      themeMode = 'system';
    }
    if (initialized) {
      credentialKind = await _authStore.credentialKind();
      _failedAttempts = await _authStore.failedAttempts();
      lockedUntil = await _authStore.lockoutUntil();
      if (lockedUntil != null && !lockedUntil!.isAfter(DateTime.now())) {
        lockedUntil = null;
        _failedAttempts = 0;
        await _authStore.setLockoutUntil(null);
        await _authStore.setFailedAttempts(0);
      } else if (lockedUntil == null && _failedAttempts >= 5) {
        lockedUntil = DateTime.now().add(const Duration(minutes: 2));
        await _authStore.setLockoutUntil(lockedUntil);
      }
      _startLockoutTicker();
    }
    capabilities = await _security.capabilities();
    bootstrapped = true;
    notifyListeners();
  }

  Future<void> createVault({
    required String secret,
    required bool isPin,
    VaultBackup? restore,
  }) async {
    if (initialized) throw StateError('A vault is already initialized.');
    await _runBusy<void>(() async {
      final databaseKey = _authStore.generateDatabaseKey();
      VaultRepository? vault;
      var created = false;
      try {
        vault = await VaultRepository.open(databaseKey, create: true);
        created = true;
        await _authStore.createCredential(
          secret: secret,
          isPin: isPin,
          databaseKey: databaseKey,
        );
        if (restore != null) {
          await vault.replaceVault(
            cards: restore.cards,
            documents: restore.documents,
            subscriptions: restore.subscriptions,
            settings: restore.settings,
          );
        }
        settings = await vault.getSettings();
      } catch (_) {
        try {
          await vault?.close();
        } catch (_) {}
        try {
          if (created) await VaultRepository.deleteDatabase();
        } catch (_) {}
        try {
          await _authStore.clearCredential();
        } catch (_) {}
        rethrow;
      }
      _repository = vault;
      initialized = true;
      credentialKind = isPin ? 'pin' : 'password';
      authenticated = true;
      lockedUntil = null;
      _failedAttempts = 0;
      _backgroundedAt = null;
      String? warning;
      try {
        await _security.configure(blockCapture: settings.captureProtection);
      } catch (_) {
        warning =
            'Vault created, but screenshot protection could not be updated.';
      }
      errorMessage = warning;
    });
    if (authenticated) {
      unawaited(_refreshNotificationsAfterChange(requestPermission: true));
    }
  }

  Future<bool> unlockWithSecret(String secret) async {
    if (isCoolingDown) return false;
    final unlocked = await _runBusy<bool>(() async {
      final valid = await _verifySecret(secret);
      if (!valid) {
        errorMessage = isCoolingDown
            ? 'Too many incorrect attempts. Unlock is paused for 2 minutes.'
            : 'That ${credentialKind == 'pin' ? 'PIN' : 'password'} is incorrect.';
        return false;
      }
      final vault = await _openVault();
      await _prepareUnlockedVault(vault);
      authenticated = true;
      lockedUntil = null;
      _backgroundedAt = null;
      errorMessage = null;
      return true;
    });
    if (unlocked) unawaited(_refreshNotificationsAfterChange());
    return unlocked;
  }

  Future<bool> unlockWithBiometrics() async {
    if (isCoolingDown) return false;
    final unlocked = await _runBusy<bool>(() async {
      try {
        final supported = await _localAuthentication.isDeviceSupported();
        if (!supported) {
          errorMessage = 'This device does not support biometric unlock. Use your master credential.';
          return false;
        }
        final available = await _localAuthentication.getAvailableBiometrics();
        if (available.isEmpty) {
          errorMessage = 'No fingerprint is enrolled on this phone. Add one in Android Settings > Security, then try again.';
          return false;
        }
        final success = await _localAuthentication.authenticate(
          localizedReason: 'Unlock your encrypted ShieldVault',
          options: const AuthenticationOptions(
            biometricOnly: true,
            stickyAuth: true,
          ),
        );
        if (!success) {
          errorMessage ??= 'Fingerprint was not recognized. Try again.';
          return false;
        }
        await _clearCredentialFailures();
        final vault = await _openVault();
        await _prepareUnlockedVault(vault);
        authenticated = true;
        lockedUntil = null;
        _backgroundedAt = null;
        errorMessage = null;
        return true;
      } on PlatformException catch (exception) {
        errorMessage = switch (exception.code) {
          local_auth_errors.lockedOut => 'Too many fingerprint tries. Wait 30 seconds or use your master credential.',
          local_auth_errors.permanentlyLockedOut => 'Fingerprint is locked by Android. Unlock the phone with its PIN, then retry.',
          local_auth_errors.notEnrolled => 'No fingerprint is enrolled. Add one in Android Settings > Security.',
          local_auth_errors.notAvailable => 'Biometric hardware is unavailable right now. Use your master credential.',
          _ => 'Fingerprint unlock was cancelled or unavailable.',
        };
        return false;
      }
    });
    if (unlocked) unawaited(_refreshNotificationsAfterChange());
    return unlocked;
  }

  Future<String?> checkBiometricSetup() async {
    try {
      final supported = await _localAuthentication.isDeviceSupported();
      if (!supported) {
        return 'This device does not support biometric unlock.';
      }
      final available = await _localAuthentication.getAvailableBiometrics();
      if (available.isEmpty) {
        return 'No fingerprint enrolled. Add one in Android Settings > Security, then retry.';
      }
      final success = await _localAuthentication.authenticate(
        localizedReason: 'Test fingerprint for ShieldVault',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      return success
          ? null
          : 'Fingerprint test failed or was cancelled. Try again.';
    } on PlatformException catch (exception) {
      return 'Fingerprint test error (${exception.code}). Use your master credential meanwhile.';
    } catch (_) {
      return 'Fingerprint test could not run on this device.';
    }
  }

  Future<bool> verifySensitiveCredential(String secret) async {
    if (busy || isCoolingDown) return false;
    return _runBusy<bool>(() => _verifySecret(secret));
  }

  Future<bool> verifySensitiveAccess(String reason) async {
    if (busy || isCoolingDown) return false;
    try {
      return await _localAuthentication.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: true),
      );
    } on PlatformException {
      return false;
    }
  }

  void lock({bool cooldown = false, String reason = 'Vault locked'}) {
    if (!authenticated && !cooldown) return;
    authenticated = false;
    shellIndex = 0;
    lockReason = reason;
    final oldRepository = _repository;
    _repository = null;
    _backgroundedAt = null;
    unawaited(_localAuthentication.stopAuthentication());
    unawaited(oldRepository?.close() ?? Future<void>.value());
    if (cooldown) {
      final deadline = DateTime.now().add(const Duration(minutes: 2));
      lockedUntil = deadline;
      unawaited(_authStore.setLockoutUntil(deadline));
      _startLockoutTicker();
    }
    notifyListeners();
  }

  Future<void> saveCard(VaultCard card) async {
    await _requireRepository().saveCard(card);
    notifyListeners();
    unawaited(_refreshNotificationsAfterChange());
  }

  Future<void> deleteCard(String id) async {
    await _requireRepository().deleteCard(id);
    notifyListeners();
    unawaited(_refreshNotificationsAfterChange());
  }

  Future<void> saveDocument(DocumentScan document) async {
    await _requireRepository().saveDocument(document);
    notifyListeners();
  }

  Future<void> deleteDocument(String id) async {
    await _requireRepository().deleteDocument(id);
    notifyListeners();
  }

  Future<void> saveSubscription(Subscription subscription) async {
    await _requireRepository().saveSubscription(subscription);
    notifyListeners();
  }

  Future<void> deleteSubscription(String id) async {
    await _requireRepository().deleteSubscription(id);
    notifyListeners();
  }

  Future<void> saveSettings(AppSettings value) async {
    await _requireRepository().saveSettings(value);
    settings = value;
    try {
      await _security.configure(blockCapture: settings.captureProtection);
    } catch (_) {
      lock(reason: 'Security settings could not be applied. Vault locked.');
      rethrow;
    }
    errorMessage = null;
    notifyListeners();
    unawaited(_refreshNotificationsAfterChange());
  }

  Future<String?> restoreBackup(VaultBackup backup) async {
    await _requireRepository().replaceVault(
      cards: backup.cards,
      documents: backup.documents,
      subscriptions: backup.subscriptions,
      settings: backup.settings,
    );
    settings = backup.settings;
    String? warning;
    try {
      await _security.configure(blockCapture: settings.captureProtection);
    } catch (_) {
      warning =
          'Vault restored, but screenshot protection could not be updated.';
      lock(reason: 'Restored security settings could not be applied.');
    }
    errorMessage = warning;
    notifyListeners();
    if (authenticated) unawaited(_refreshNotificationsAfterChange());
    return warning;
  }

  Future<void> changeCredential({
    required String oldSecret,
    required String newSecret,
    required bool isPin,
  }) async {
    await _runBusy<void>(() async {
      if (!await _verifySecret(oldSecret)) {
        throw ArgumentError(
          isCoolingDown
              ? 'Credential verification is temporarily locked.'
              : 'Current credential is incorrect.',
        );
      }
      final databaseKey = await _authStore.databaseKey();
      if (databaseKey == null) throw StateError('Vault key is missing.');
      await _authStore.createCredential(
        secret: newSecret,
        isPin: isPin,
        databaseKey: databaseKey,
      );
      credentialKind = isPin ? 'pin' : 'password';
      notifyListeners();
    });
  }

  Future<void> markBackupComplete() async {
    final next = settings.copyWith(lastBackupAt: DateTime.now());
    await _requireRepository().saveSettings(next);
    settings = next;
    notifyListeners();
  }

  Future<void> setThemeMode(String value) async {
    themeMode = value;
    notifyListeners();
    try {
      await _authStore.setThemeMode(value);
    } catch (_) {}
  }

  Future<void> refreshCapabilities() async {
    capabilities = await _security.capabilities();
    notifyListeners();
  }

  Future<bool> _verifySecret(String secret) async {
    if (isCoolingDown) return false;
    final valid = await _authStore.verifyCredential(secret);
    if (valid) {
      await _clearCredentialFailures();
    } else {
      _failedAttempts++;
      await _authStore.setFailedAttempts(_failedAttempts);
      if (_failedAttempts >= 5) {
        lockedUntil = DateTime.now().add(const Duration(minutes: 2));
        await _authStore.setLockoutUntil(lockedUntil);
        _startLockoutTicker();
      }
    }
    return valid;
  }

  Future<void> _clearCredentialFailures() async {
    _failedAttempts = 0;
    lockedUntil = null;
    _lockoutTicker?.cancel();
    await _authStore.setFailedAttempts(0);
    await _authStore.setLockoutUntil(null);
  }

  Future<VaultRepository> _openVault() async {
    final key = await _authStore.databaseKey();
    if (key == null) throw StateError('Vault key is missing.');
    final vault = await VaultRepository.open(key);
    try {
      final loadedSettings = await vault.getSettings();
      _repository = vault;
      settings = loadedSettings;
      return vault;
    } catch (_) {
      await vault.close();
      rethrow;
    }
  }

  Future<void> _prepareUnlockedVault(VaultRepository vault) async {
    try {
      await _security.configure(blockCapture: settings.captureProtection);
    } catch (_) {
      await vault.close();
      _repository = null;
      rethrow;
    }
  }

  Future<String?> _refreshNotificationsSafely() async {
    if (!authenticated) return null;
    try {
      await _notifications.refresh(await repository.getCards(), settings);
      return null;
    } catch (_) {
      return 'Vault is available, but renewal notifications could not be refreshed.';
    }
  }

  Future<void> _refreshNotificationsAfterChange({
    bool requestPermission = false,
  }) async {
    if (requestPermission) {
      try {
        await _notifications.requestPermission();
      } catch (_) {}
    }
    if (!authenticated) return;
    final warning = await _refreshNotificationsSafely();
    if (!authenticated) return;
    errorMessage ??= warning;
    notifyListeners();
  }

  VaultRepository _requireRepository() => repository;

  Future<T> _runBusy<T>(Future<T> Function() action) async {
    if (busy) throw StateError('Another secure operation is already running.');
    busy = true;
    errorMessage = null;
    notifyListeners();
    try {
      return await action();
    } catch (error) {
      final String? message;
      if (error is ArgumentError) {
        message = error.message?.toString();
      } else if (error is StateError) {
        message = error.message;
      } else {
        message = null;
      }
      errorMessage = message ?? 'The secure operation could not be completed.';
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void _startLockoutTicker() {
    _lockoutTicker?.cancel();
    if (lockedUntil == null || !lockedUntil!.isAfter(DateTime.now())) return;
    _lockoutTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isCoolingDown) {
        lockedUntil = null;
        _failedAttempts = 0;
        _lockoutTicker?.cancel();
        unawaited(_authStore.setLockoutUntil(null));
        unawaited(_authStore.setFailedAttempts(0));
        notifyListeners();
      } else {
        notifyListeners();
      }
    });
  }

  Duration get cooldownRemaining {
    final deadline = lockedUntil;
    if (deadline == null) return Duration.zero;
    final remaining = deadline.difference(DateTime.now());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (state == AppLifecycleState.resumed && authenticated) {
      final backgroundedAt = _backgroundedAt;
      _backgroundedAt = null;
      if (backgroundedAt != null &&
          DateTime.now().difference(backgroundedAt) >=
              Duration(minutes: settings.autoLockMinutes)) {
        lock(reason: 'Vault locked after the automatic timeout.');
      }
    }
  }

  @override
  void didChangePlatformBrightness() {
    notifyListeners();
  }

  @override
  void dispose() {
    _lockoutTicker?.cancel();
    _securitySubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_repository?.close() ?? Future<void>.value());
    super.dispose();
  }
}
