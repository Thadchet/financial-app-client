import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/strings.dart';

import '../../db/database.dart';
import '../../db/providers.dart';
import '../../sync/sync_controller.dart';
import '../auth/auth_service.dart';

final emailProvider = StreamProvider<String?>((ref) {
  return ref.watch(databaseProvider).watchKv(KvKeys.email);
});

/// Settings changes made from the account screen (A4).
class AccountActions {
  AccountActions(this._ref);

  final Ref _ref;

  AppDatabase get _db => _ref.read(databaseProvider);

  Future<void> rename(String name) =>
      _db.writeKv(KvKeys.displayName, name.trim());

  Future<void> setCycleStartDay(int day) =>
      _db.writeKv(KvKeys.cycleStartDay, '$day');

  Future<void> setLanguage(AppLanguage language) =>
      _db.writeKv(KvKeys.language, language.code);

  Future<void> setThemeMode(ThemeMode mode) =>
      _db.writeKv(KvKeys.themeMode, mode.name);

  /// Sign out of Google. Pushes what it can first, then clears the local
  /// cache as the design specifies (signing in again pulls it back) and
  /// returns to A1.
  ///
  /// [flush] is false when sync itself found this device signed out.
  Future<void> signOut({bool flush = true}) async {
    if (flush) {
      await _ref
          .read(syncControllerProvider.notifier)
          .syncNow()
          .timeout(const Duration(seconds: 5), onTimeout: () => false);
    }
    await _forgetThisDevice();
    await _ref.read(authServiceProvider).signOut();
    await _db.resetAll();
  }

  Future<void> _forgetThisDevice() async {
    final backend = _ref.read(syncBackendProvider);
    final id = await _db.readKv(KvKeys.deviceId);
    if (backend?.userId == null || id == null) return;
    try {
      await backend!.forgetDevice(id).timeout(const Duration(seconds: 5));
    } catch (_) {
      // Offline: the row stays in the list until someone removes it.
    }
  }

  /// Delete everything on this device (guest), plus the server account and
  /// its data (Google or Apple). Apple accounts first revoke the app's Apple
  /// tokens, which needs one more Apple confirmation. Throws, leaving
  /// everything in place, when the server account could not be deleted.
  /// Returns false, changing nothing, when the user cancelled Apple's sheet.
  /// Back to A1.
  Future<bool> deleteAll() async {
    final backend = _ref.read(syncBackendProvider);
    final auth = _ref.read(authServiceProvider);
    if (backend?.userId != null) {
      final mode = await _db.readKv(KvKeys.signInMode);
      if (mode == SignInMode.apple.name && !await auth.revokeApple()) {
        return false;
      }
      await backend!.deleteAccount();
    }
    await auth.signOut();
    await _db.resetAll();
    return true;
  }
}

final accountActionsProvider = Provider(AccountActions.new);
