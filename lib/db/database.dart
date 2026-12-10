import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:uuid/uuid.dart';

import 'seed.dart';
import 'tables.dart';

export 'tables.dart';

part 'database.g.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

@DriftDatabase(
  tables: [Accounts, Categories, Transactions, Budgets, Outbox, Kv],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'wallet'));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await seedDefaults(this);
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(budgets);
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Queue a row for the sync engine. Call inside the same transaction as
  /// the write it describes.
  Future<void> enqueue(String entity, String rowId) =>
      into(outbox).insert(OutboxCompanion.insert(entity: entity, rowId: rowId));

  /// Wipes every table, including settings, and re-creates the default
  /// categories and account: the app is back to its first launch (A1).
  /// Wipes everything except device preferences (UI language, theme).
  Future<void> resetAll() => transaction(() async {
    final language = await readKv(KvKeys.language);
    final themeMode = await readKv(KvKeys.themeMode);
    for (final table in allTables.toList().reversed) {
      await delete(table).go();
    }
    await seedDefaults(this);
    if (language != null) await writeKv(KvKeys.language, language);
    if (themeMode != null) await writeKv(KvKeys.themeMode, themeMode);
  });

  Future<String?> readKv(String key) async {
    final row = await (select(
      kv,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Stream<String?> watchKv(String key) =>
      (select(kv)..where((t) => t.key.equals(key))).watchSingleOrNull().map(
        (row) => row?.value,
      );

  Future<void> writeKv(String key, String value) =>
      into(kv)
          .insertOnConflictUpdate(KvCompanion.insert(key: key, value: value));
}

abstract final class KvKeys {
  static const lastAccountId = 'last_account_id';

  /// 'guest', 'google' or 'apple' once the user is past the welcome screen (A1).
  /// Missing = first launch.
  static const signInMode = 'sign_in_mode';

  /// 1–28, default 1. Set on onboarding (A3) / account screen (A4).
  static const cycleStartDay = 'cycle_start_day';

  /// Shown in the home greeting. Null for guests until they set one.
  static const displayName = 'display_name';

  /// Google or Apple account email, shown on the account screen (A4).
  static const email = 'email';

  /// ISO 4217 code. Only 'THB' for now.
  static const currency = 'currency';

  /// '1' once first-time setup (A3) was finished or skipped.
  static const setupDone = 'setup_done';

  /// '1'/'0': move rows written before Google sign-in into the account on
  /// first sync (A3 toggle). Read by the sync engine.
  static const mergeLocalData = 'merge_local_data';

  /// ISO 8601 UTC time of the Google sign-in. Rows created earlier are the
  /// guest data [mergeLocalData] talks about.
  static const signedInAt = 'signed_in_at';

  /// Server user the local data was last synced with.
  static const syncUserId = 'sync_user_id';

  /// ISO 8601 UTC time of the last successful sync.
  static const lastSyncAt = 'last_sync_at';

  /// UUID of this install in the server's device list.
  static const deviceId = 'device_id';

  /// + table name: highest `server_seq` pulled for that table.
  /// UI language, 'th' or 'en'. Missing = Thai. Kept across resets.
  static const language = 'language';

  /// 'light', 'dark' or 'system'. Missing = system. Kept across resets.
  static const themeMode = 'theme_mode';

  static const syncCursorPrefix = 'sync_cursor_';
}
