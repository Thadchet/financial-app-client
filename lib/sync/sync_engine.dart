import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../db/database.dart';
import 'row_codec.dart';
import 'sync_backend.dart';

/// Thrown by [SyncEngine.sync] when no server user is signed in.
class SyncSignedOut implements Exception {
  const SyncSignedOut();
}

class SyncReport {
  const SyncReport({required this.pushed, required this.pulled});

  final int pushed;
  final int pulled;

  @override
  String toString() => 'SyncReport(pushed: $pushed, pulled: $pulled)';
}

/// Two-way sync between the local Drift database and a [SyncBackend].
///
/// One run: pull every table's changes since its cursor, adopt guest data on
/// the first run for this user, then push every queued or never-pushed row.
/// Conflicts resolve by `updated_at`, newest wins, on both sides.
///
/// Safe to call often: concurrent calls share one run, and a failure leaves
/// the outbox and cursors where they were, so the next run retries.
class SyncEngine {
  SyncEngine(this._db, this._backend);

  final AppDatabase _db;
  final SyncBackend _backend;

  static const pageSize = 500;
  static const pushChunk = 200;

  Future<SyncReport>? _running;

  Future<SyncReport> sync() =>
      _running ??= _run().whenComplete(() => _running = null);

  Future<SyncReport> _run() async {
    final user = _backend.userId;
    if (user == null) throw const SyncSignedOut();

    final firstRun = await _db.readKv(KvKeys.syncUserId) != user;
    if (firstRun) {
      for (final t in SyncTable.values) {
        await _db.writeKv(_cursorKey(t), '0');
      }
    }

    var pulled = 0;
    for (final t in SyncTable.values) {
      pulled += await _pull(t);
    }
    if (firstRun) await _adoptLocalData();

    var pushed = 0;
    for (final t in SyncTable.values) {
      pushed += await _push(t, user);
    }

    await _db.transaction(() async {
      if (firstRun) await _db.writeKv(KvKeys.syncUserId, user);
      await _db.writeKv(
        KvKeys.lastSyncAt,
        DateTime.now().toUtc().toIso8601String(),
      );
    });
    return SyncReport(pushed: pushed, pulled: pulled);
  }

  // ---------------------------------------------------------------- pull

  Future<int> _pull(SyncTable t) async {
    var cursor = int.parse(await _db.readKv(_cursorKey(t)) ?? '0');
    var total = 0;
    while (true) {
      final rows = await _backend.pull(t, cursor, pageSize);
      if (rows.isEmpty) break;
      await _db.transaction(() async {
        for (final r in rows) {
          await _applyRemote(t, r);
          cursor = math.max(cursor, (r['server_seq']! as num).toInt());
        }
        await _db.writeKv(_cursorKey(t), '$cursor');
      });
      total += rows.length;
      if (rows.length < pageSize) break;
    }
    return total;
  }

  /// Stores a server row locally unless the local copy has a newer change
  /// still waiting to be pushed.
  Future<void> _applyRemote(SyncTable t, RemoteRow remote) async {
    final id = remote['id']! as String;
    final seq = (remote['server_seq']! as num).toInt();
    final local = await _db
        .customSelect(
          'SELECT updated_at, server_seq FROM ${t.sqlName} WHERE id = ?',
          variables: [Variable(id)],
        )
        .getSingleOrNull();
    if (local != null) {
      if (local.read<int?>('server_seq') == seq) return; // already have it
      final pending = await _hasPending(t, id);
      if (pending &&
          local.read<int>('updated_at') > RowCodec.remoteUpdatedAt(remote)) {
        return; // ours is newer; the push will win on the server too
      }
    }
    await _upsertLocal(t, RowCodec.toLocal(remote, _columns(t)));
    await _dropOutbox(t, id);
  }

  // ---------------------------------------------------------------- push

  Future<int> _push(SyncTable t, String user) async {
    final maxSeq = await _db
        .customSelect(
          'SELECT MAX(seq) AS m FROM outbox WHERE entity = ?',
          variables: [Variable(t.sqlName)],
        )
        .map((r) => r.read<int?>('m'))
        .getSingle();
    final ids = await _db
        .customSelect(
          'SELECT id FROM ${t.sqlName} WHERE server_seq IS NULL '
          'UNION SELECT row_id FROM outbox WHERE entity = ? AND seq <= ?',
          variables: [Variable(t.sqlName), Variable(maxSeq ?? 0)],
        )
        .map((r) => r.read<String>('id'))
        .get();

    for (var i = 0; i < ids.length; i += pushChunk) {
      final chunk = ids.sublist(i, math.min(i + pushChunk, ids.length));
      final rows = await _db
          .customSelect(
            'SELECT * FROM ${t.sqlName} '
            'WHERE id IN (${List.filled(chunk.length, '?').join(',')})',
            variables: [for (final id in chunk) Variable(id)],
          )
          .get();
      final payload = [
        for (final r in rows) {...RowCodec.toRemote(r.data), 'user_id': user},
      ];
      final stored = await _backend.push(t, payload);

      await _db.transaction(() async {
        for (final s in stored) {
          final id = s['id']! as String;
          final localUpdated = await _db
              .customSelect(
                'SELECT updated_at FROM ${t.sqlName} WHERE id = ?',
                variables: [Variable(id)],
              )
              .map((r) => r.read<int>('updated_at'))
              .getSingleOrNull();
          // Edited again while the push was in flight: keep the edit, its
          // newer outbox entry pushes it next time.
          if (localUpdated == null ||
              localUpdated <= RowCodec.remoteUpdatedAt(s)) {
            await _upsertLocal(t, RowCodec.toLocal(s, _columns(t)));
          }
          await _db.customUpdate(
            'DELETE FROM outbox WHERE entity = ? AND row_id = ? AND seq <= ?',
            variables: [
              Variable(t.sqlName),
              Variable(id),
              Variable(maxSeq ?? 0),
            ],
            updates: {_db.outbox},
            updateKind: UpdateKind.delete,
          );
        }
      });
    }
    return ids.length;
  }

  // -------------------------------------------------- first run for a user

  /// Guest rows meet the account's server data for the first time.
  ///
  /// Rows that duplicate a server row by name (the default categories and
  /// เงินสด, created on every device) are folded into the server row.
  /// When the user turned off "bring local data" on A3, rows created before
  /// signing in are dropped, except what the app needs to stay usable.
  Future<void> _adoptLocalData() => _db.transaction(() async {
    await _foldDuplicates(
      SyncTable.categories,
      key: 'kind, name',
      ref: 'category_id',
    );
    await _foldDuplicates(
      SyncTable.accounts,
      key: 'type, name',
      ref: 'account_id',
    );
    // After categories, so both sides point at the same category ids.
    await _foldDuplicates(SyncTable.budgets, key: 'category_id');

    if (await _db.readKv(KvKeys.mergeLocalData) != '0') return;
    final signedInAt = await _db.readKv(KvKeys.signedInAt);
    final before = signedInAt == null
        ? 1 << 62
        : DateTime.parse(signedInAt).millisecondsSinceEpoch ~/ 1000;

    await _deleteUnsynced(
      'transactions',
      'server_seq IS NULL AND created_at < ?',
      [Variable(before)],
    );
    await _deleteUnsynced('budgets', 'server_seq IS NULL AND created_at < ?', [
      Variable(before),
    ]);
    await _deleteUnsynced(
      'accounts',
      'server_seq IS NULL AND created_at < ? '
          'AND id NOT IN (SELECT account_id FROM transactions) '
          'AND EXISTS (SELECT 1 FROM accounts s WHERE s.server_seq IS NOT NULL '
          'AND s.deleted_at IS NULL AND s.archived = 0)',
      [Variable(before)],
    );
    await _deleteUnsynced(
      'categories',
      'server_seq IS NULL AND created_at < ? '
          'AND id NOT IN (SELECT category_id FROM transactions) '
          'AND EXISTS (SELECT 1 FROM categories s WHERE s.server_seq IS NOT NULL '
          'AND s.kind = categories.kind AND s.deleted_at IS NULL '
          'AND s.archived = 0)',
      [Variable(before)],
    );
  });

  Future<void> _foldDuplicates(
    SyncTable t, {
    required String key,
    String? ref,
  }) async {
    final cols = key.split(',').map((c) => c.trim()).toList();
    final match = cols.map((c) => 'l.$c IS s.$c').join(' AND ');
    final pairs = await _db
        .customSelect(
          'SELECT l.id AS local_id, MIN(s.id) AS server_id '
          'FROM ${t.sqlName} l JOIN ${t.sqlName} s ON $match '
          'WHERE l.server_seq IS NULL AND s.server_seq IS NOT NULL '
          'AND s.deleted_at IS NULL AND l.deleted_at IS NULL '
          'GROUP BY l.id',
        )
        .get();
    for (final p in pairs) {
      final localId = p.read<String>('local_id');
      final serverId = p.read<String>('server_id');
      if (ref != null) {
        await _db.customUpdate(
          'UPDATE transactions SET $ref = ? WHERE $ref = ?',
          variables: [Variable(serverId), Variable(localId)],
          updates: {_db.transactions},
        );
      }
      if (t == SyncTable.categories) {
        await _db.customUpdate(
          'UPDATE budgets SET category_id = ?, updated_at = ? '
          'WHERE category_id = ?',
          variables: [
            Variable(serverId),
            Variable(DateTime.now().millisecondsSinceEpoch ~/ 1000),
            Variable(localId),
          ],
          updates: {_db.budgets},
        );
      }
      // Remapped rows are unsynced, so the push sends the new reference.
      await _deleteUnsynced(t.sqlName, 'id = ?', [Variable(localId)]);
    }
  }

  Future<void> _deleteUnsynced(
    String table,
    String where,
    List<Variable> vars,
  ) async {
    await _db.customUpdate(
      'DELETE FROM outbox WHERE entity = ? '
      'AND row_id IN (SELECT id FROM $table WHERE $where)',
      variables: [Variable(table), ...vars],
      updates: {_db.outbox},
      updateKind: UpdateKind.delete,
    );
    await _db.customUpdate(
      'DELETE FROM $table WHERE $where',
      variables: vars,
      updates: {_tableOf(table)},
      updateKind: UpdateKind.delete,
    );
  }

  // ------------------------------------------------------------- helpers

  String _cursorKey(SyncTable t) => '${KvKeys.syncCursorPrefix}${t.name}';

  TableInfo<Table, Object?> _tableOf(String name) =>
      _db.allTables.firstWhere((x) => x.actualTableName == name);

  List<String> _columns(SyncTable t) => [
    for (final c in _tableOf(t.sqlName).$columns) c.name,
  ];

  Future<bool> _hasPending(SyncTable t, String id) async =>
      await _db
          .customSelect(
            'SELECT 1 FROM outbox WHERE entity = ? AND row_id = ? LIMIT 1',
            variables: [Variable(t.sqlName), Variable(id)],
          )
          .getSingleOrNull() !=
      null;

  Future<void> _dropOutbox(SyncTable t, String id) => _db.customUpdate(
    'DELETE FROM outbox WHERE entity = ? AND row_id = ?',
    variables: [Variable(t.sqlName), Variable(id)],
    updates: {_db.outbox},
    updateKind: UpdateKind.delete,
  );

  Future<void> _upsertLocal(SyncTable t, Map<String, Object?> values) {
    final cols = values.keys.toList();
    final updates = cols
        .where((c) => c != 'id')
        .map((c) => '$c = excluded.$c')
        .join(', ');
    return _db.customInsert(
      'INSERT INTO ${t.sqlName} (${cols.join(', ')}) '
      'VALUES (${List.filled(cols.length, '?').join(', ')}) '
      'ON CONFLICT(id) DO UPDATE SET $updates',
      variables: [for (final c in cols) Variable<Object>(values[c])],
      updates: {_tableOf(t.sqlName)},
    );
  }
}
