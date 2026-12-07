import 'dart:async';

import 'package:drift/drift.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../db/database.dart';
import '../db/providers.dart';
import '../features/auth/auth_service.dart';
import '../features/settings/account_actions.dart';
import 'devices.dart';
import 'supabase_backend.dart';
import 'sync_backend.dart';
import 'sync_engine.dart';

/// Null when this build has no sync server configured.
final syncBackendProvider = Provider<SyncBackend?>(
  (_) => SupabaseConfig.isConfigured
      ? SupabaseSyncBackend(Supabase.instance.client)
      : null,
);

final syncEngineProvider = Provider<SyncEngine?>((ref) {
  final backend = ref.watch(syncBackendProvider);
  return backend == null
      ? null
      : SyncEngine(ref.watch(databaseProvider), backend);
});

/// When the last sync finished (A4 sync card).
final lastSyncAtProvider = StreamProvider<DateTime?>((ref) {
  return ref
      .watch(databaseProvider)
      .watchKv(KvKeys.lastSyncAt)
      .map((v) => v == null ? null : DateTime.parse(v).toLocal());
});

enum SyncPhase {
  /// Guest, or no server in this build.
  off,
  idle,
  syncing,

  /// The last run failed (usually offline); retried automatically.
  failed,
}

/// Runs sync while a Google user is signed in: on start, when the app comes
/// back to the foreground, a few seconds after local changes, and on demand.
class SyncController extends Notifier<SyncPhase> {
  static const debounce = Duration(seconds: 3);
  static const retryAfter = Duration(seconds: 30);

  Timer? _timer;
  DateTime? _due;
  AppLifecycleListener? _lifecycle;

  @override
  SyncPhase build() {
    final signedIn = ref.watch(signInModeProvider).value?.hasAccount ?? false;
    final engine = ref.watch(syncEngineProvider);
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
      _lifecycle?.dispose();
      _lifecycle = null;
    });
    if (!signedIn || engine == null) return SyncPhase.off;

    _lifecycle = AppLifecycleListener(onResume: () => schedule(Duration.zero));
    // Every local write lands in the outbox; sync shortly after it settles.
    ref.listen(pendingSyncCountProvider, (_, next) {
      if ((next.value ?? 0) > 0) schedule(debounce);
    });
    schedule(Duration.zero);
    return SyncPhase.idle;
  }

  /// Runs a sync after [delay], unless one is already due sooner.
  void schedule(Duration delay) {
    final due = DateTime.now().add(delay);
    if (_timer?.isActive ?? false) {
      if (!due.isBefore(_due!)) return;
      _timer!.cancel();
    }
    _due = due;
    _timer = Timer(delay, () => unawaited(syncNow()));
  }

  /// Returns false when sync is off or the run failed.
  ///
  /// Each run also checks this device in. When it was signed out from
  /// another device, its pending changes are pushed and it then leaves
  /// (local data wiped, back to A1), as it does when its session was ended.
  Future<bool> syncNow() async {
    final engine = ref.read(syncEngineProvider);
    final backend = ref.read(syncBackendProvider);
    if (state == SyncPhase.off || engine == null || backend == null) {
      return false;
    }
    _timer?.cancel();
    state = SyncPhase.syncing;
    try {
      final revoked = await _checkIn(backend);
      await engine.sync();
      if (revoked) {
        await _leave();
        return true;
      }
      if (ref.mounted) state = SyncPhase.idle;
      return true;
    } on SyncSignedOut {
      await _leave();
      return false;
    } catch (e, st) {
      debugPrint('sync failed: $e\n$st');
      if (ref.mounted) {
        state = SyncPhase.failed;
        schedule(retryAfter);
      }
      return false;
    }
  }

  Future<bool> _checkIn(SyncBackend backend) async {
    if (backend.userId == null) throw const SyncSignedOut();
    final me = await describeThisDevice();
    final row = await backend.checkInDevice(
      id: await localDeviceId(ref.read(databaseProvider)),
      name: me.name,
      platform: me.platform,
    );
    return row['revoked_at'] != null;
  }

  Future<void> _leave() =>
      ref.read(accountActionsProvider).signOut(flush: false);
}

final syncControllerProvider = NotifierProvider<SyncController, SyncPhase>(
  SyncController.new,
);

/// Local writes not yet sent to the server (outbox rows).
final pendingSyncCountProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  final n = db.outbox.seq.count();
  final q = db.selectOnly(db.outbox)..addColumns([n]);
  return q.map((r) => r.read(n) ?? 0).watchSingle();
});
