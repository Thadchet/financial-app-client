import 'package:financial_wallet/sync/sync_backend.dart';

/// In-memory server with the same rules as the Postgres triggers in
/// supabase/migrations: one global `server_seq`, last write wins by
/// `updated_at`, rows scoped to `user_id`.
class FakeServer {
  int _seq = 0;
  final tables = {for (final t in SyncTable.values) t: <String, RemoteRow>{}};
  final devices = <String, RemoteRow>{};
  final _clients = <FakeBackend>[];

  List<RemoteRow> rowsOf(SyncTable t, {bool includeDeleted = false}) => [
    for (final r in tables[t]!.values)
      if (includeDeleted || r['deleted_at'] == null) r,
  ];

  FakeBackend client(String? userId) {
    final c = FakeBackend(this, userId);
    _clients.add(c);
    return c;
  }

  /// A device of [userId] seen at [lastSeen], as if another phone checked in.
  void addDevice(
    String id,
    String userId, {
    required String name,
    required DateTime lastSeen,
  }) => devices[id] = {
    'id': id,
    'user_id': userId,
    'name': name,
    'platform': 'ios',
    'last_seen_at': lastSeen.toUtc().toIso8601String(),
    'revoked_at': null,
  };
}

class FakeBackend implements SyncBackend {
  FakeBackend(this.server, this.userId);

  final FakeServer server;

  @override
  String? userId;

  /// When set, the next call throws it once (simulates going offline).
  Object? failNext;

  int pushCalls = 0;

  void _maybeFail() {
    final f = failNext;
    if (f != null) {
      failNext = null;
      throw f;
    }
  }

  @override
  Future<List<RemoteRow>> push(SyncTable table, List<RemoteRow> rows) async {
    _maybeFail();
    pushCalls++;
    final store = server.tables[table]!;
    final out = <RemoteRow>[];
    for (final r in rows) {
      final existing = store[r['id']];
      if (existing != null && existing['user_id'] != userId) {
        throw StateError('row belongs to another user');
      }
      if (existing != null &&
          DateTime.parse(r['updated_at']! as String)
              .isBefore(DateTime.parse(existing['updated_at']! as String))) {
        out.add(Map.of(existing));
        continue;
      }
      final stored = {...r, 'user_id': userId, 'server_seq': ++server._seq};
      store[r['id']! as String] = stored;
      out.add(Map.of(stored));
    }
    return out;
  }

  @override
  Future<List<RemoteRow>> pull(SyncTable table, int afterSeq, int limit) async {
    _maybeFail();
    final rows =
        server.tables[table]!.values
            .where(
              (r) =>
                  r['user_id'] == userId &&
                  (r['server_seq']! as int) > afterSeq,
            )
            .toList()
          ..sort(
            (a, b) =>
                (a['server_seq']! as int).compareTo(b['server_seq']! as int),
          );
    return [for (final r in rows.take(limit)) Map.of(r)];
  }

  @override
  Future<void> deleteAccount() async {
    _maybeFail();
    final me = userId;
    for (final t in server.tables.values) {
      t.removeWhere((_, r) => r['user_id'] == me);
    }
    server.devices.removeWhere((_, r) => r['user_id'] == me);
    for (final c in server._clients) {
      if (c.userId == me) c.userId = null;
    }
  }

  @override
  Future<RemoteRow> checkInDevice({
    required String id,
    required String name,
    required String platform,
  }) async {
    _maybeFail();
    final row = server.devices[id] ??= {
      'id': id,
      'user_id': userId,
      'revoked_at': null,
    };
    row
      ..['name'] = name
      ..['platform'] = platform
      ..['last_seen_at'] = DateTime.now().toUtc().toIso8601String();
    return Map.of(row);
  }

  @override
  Future<List<RemoteRow>> listDevices() async {
    _maybeFail();
    return [
      for (final r in server.devices.values)
        if (r['user_id'] == userId && r['revoked_at'] == null) Map.of(r),
    ];
  }

  @override
  Future<void> revokeDevices(List<String> ids) async {
    _maybeFail();
    for (final id in ids) {
      final r = server.devices[id];
      if (r != null && r['user_id'] == userId) {
        r['revoked_at'] = DateTime.now().toUtc().toIso8601String();
      }
    }
  }

  @override
  Future<void> signOutOtherSessions() async {
    _maybeFail();
    for (final c in server._clients) {
      if (!identical(c, this) && c.userId == userId) c.userId = null;
    }
  }

  @override
  Future<void> forgetDevice(String id) async {
    _maybeFail();
    server.devices.remove(id);
  }
}
