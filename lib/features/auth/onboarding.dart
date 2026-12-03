import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../db/database.dart';
import '../../db/providers.dart';
import 'auth_service.dart';

/// Where a user is in the first-launch flow: A1 → A3 → app.
enum OnboardingStage { welcome, setup, done }

final setupDoneProvider = StreamProvider<bool>((ref) {
  return ref
      .watch(databaseProvider)
      .watchKv(KvKeys.setupDone)
      .map((v) => v == '1');
});

/// Null while the settings are still loading.
final onboardingStageProvider = Provider<OnboardingStage?>((ref) {
  final mode = ref.watch(signInModeProvider);
  final setupDone = ref.watch(setupDoneProvider);
  if (!mode.hasValue || !setupDone.hasValue) return null;
  if (mode.value == null) return OnboardingStage.welcome;
  if (setupDone.value != true) return OnboardingStage.setup;
  return OnboardingStage.done;
});

/// Rows written on this device before signing in (no owner yet). The A3
/// merge card appears only for Google users who have some.
final localOnlyTransactionCountProvider = StreamProvider.autoDispose<int>((
  ref,
) {
  final db = ref.watch(databaseProvider);
  final t = db.transactions;
  final n = t.id.count();
  final q = db.selectOnly(t)
    ..addColumns([n])
    ..where(t.userId.isNull() & t.deletedAt.isNull());
  return q.map((r) => r.read(n) ?? 0).watchSingle();
});

class SetupValues {
  const SetupValues({
    required this.displayName,
    required this.cycleStartDay,
    this.currency = 'THB',
    this.mergeLocalData,
  });

  final String displayName;
  final int cycleStartDay;
  final String currency;

  /// Null when the merge question was not shown.
  final bool? mergeLocalData;
}

class SetupActions {
  SetupActions(this._ref);

  final Ref _ref;

  Future<void> finish(SetupValues v) {
    final db = _ref.read(databaseProvider);
    return db.transaction(() async {
      await db.writeKv(KvKeys.displayName, v.displayName.trim());
      await db.writeKv(KvKeys.cycleStartDay, '${v.cycleStartDay}');
      await db.writeKv(KvKeys.currency, v.currency);
      if (v.mergeLocalData case final m?) {
        await db.writeKv(KvKeys.mergeLocalData, m ? '1' : '0');
      }
      await db.writeKv(KvKeys.setupDone, '1');
    });
  }

  /// Keeps every default (cycle day 1, THB, no name for guests).
  Future<void> skip() =>
      _ref.read(databaseProvider).writeKv(KvKeys.setupDone, '1');
}

final setupActionsProvider = Provider(SetupActions.new);
