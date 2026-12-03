import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  /// its data (Google). Throws, leaving everything in place, when the server
  /// account could not be deleted. Back to A1.
  Future<void> deleteAll() async {
    final backend = _ref.read(syncBackendProvider);
    if (backend?.userId != null) await backend!.deleteAccount();
    await _ref.read(authServiceProvider).signOut();
    await _db.resetAll();
  }
}

final accountActionsProvider = Provider(AccountActions.new);
