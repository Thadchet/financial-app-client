/// One synced table. Push and pull run in this order so a transaction's
/// account and category always reach the other side first.
enum SyncTable {
  accounts,
  categories,
  transactions,
  budgets;

  /// Same name locally (SQLite), on the server (Postgres) and in the outbox.
  String get sqlName => name;
}

/// A row as the server sees it: snake_case column names, JSON values.
typedef RemoteRow = Map<String, Object?>;

/// Server side of sync. Implemented by Supabase in the app and by an
/// in-memory fake in tests.
///
/// The server owns `server_seq`: every accepted insert or update gets the
/// next value of one global sequence, so "everything after N" is a complete
/// change feed. A write whose `updated_at` is older than the stored row is
/// ignored (last write wins) and the stored row comes back instead.
abstract interface class SyncBackend {
  /// The signed-in server user, or null when signed out.
  String? get userId;

  /// Upserts [rows] and returns the stored version of each (with
  /// `server_seq`), in any order.
  Future<List<RemoteRow>> push(SyncTable table, List<RemoteRow> rows);

  /// Rows of the signed-in user with `server_seq > afterSeq`, oldest first.
  Future<List<RemoteRow>> pull(SyncTable table, int afterSeq, int limit);

  /// Deletes the signed-in user's server account with all its rows and
  /// devices, and ends every session of it (A4 ลบบัญชีและข้อมูลทั้งหมด).
  Future<void> deleteAccount();

  // ------------------------------------------------- signed-in devices

  /// Registers or refreshes this device (`last_seen_at` = now) and returns
  /// the stored row, whose `revoked_at` says whether it was signed out from
  /// another device. Never clears `revoked_at`.
  Future<RemoteRow> checkInDevice({
    required String id,
    required String name,
    required String platform,
  });

  /// Devices of the signed-in user that were not signed out.
  Future<List<RemoteRow>> listDevices();

  /// Marks [ids] signed out; each leaves on its next check-in.
  Future<void> revokeDevices(List<String> ids);

  /// Ends every other session of this user now (refresh tokens revoked).
  Future<void> signOutOtherSessions();

  /// Removes this device's row (normal sign-out). Best effort.
  Future<void> forgetDevice(String id);
}
