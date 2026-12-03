import 'sync_backend.dart';

/// Converts between raw SQLite values (what drift stores) and the server's
/// JSON. Every synced table shares the same column conventions, so one
/// codec covers all of them:
///
/// - timestamps are unix seconds locally, ISO 8601 UTC remotely;
/// - `occurred_on` is a local calendar date, `yyyy-MM-dd` remotely;
/// - booleans are 0/1 locally;
/// - `server_seq` is never sent: the server assigns it.
abstract final class RowCodec {
  static const _timestamps = {'created_at', 'updated_at', 'deleted_at'};
  static const _dates = {'occurred_on'};
  static const _bools = {'archived'};

  static RemoteRow toRemote(Map<String, Object?> local) => {
    for (final MapEntry(:key, :value) in local.entries)
      if (key != 'server_seq') key: _out(key, value),
  };

  /// Only the columns in [columns] are kept, so a server column the app does
  /// not know yet can't break the local insert.
  static Map<String, Object?> toLocal(
    RemoteRow remote,
    Iterable<String> columns,
  ) => {
    for (final c in columns)
      if (remote.containsKey(c)) c: _in(c, remote[c]),
  };

  static Object? _out(String column, Object? v) {
    if (v == null) return null;
    if (_timestamps.contains(column)) {
      return DateTime.fromMillisecondsSinceEpoch(
        (v as int) * 1000,
        isUtc: true,
      ).toIso8601String();
    }
    if (_dates.contains(column)) {
      final d = DateTime.fromMillisecondsSinceEpoch((v as int) * 1000);
      return '${d.year.toString().padLeft(4, '0')}-'
          '${d.month.toString().padLeft(2, '0')}-'
          '${d.day.toString().padLeft(2, '0')}';
    }
    if (_bools.contains(column)) return v == 1 || v == true;
    return v;
  }

  static Object? _in(String column, Object? v) {
    if (v == null) return null;
    if (_timestamps.contains(column)) {
      return DateTime.parse(v as String).millisecondsSinceEpoch ~/ 1000;
    }
    if (_dates.contains(column)) {
      final d = DateTime.parse(v as String);
      return DateTime(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 1000;
    }
    if (_bools.contains(column)) return v == true || v == 1 ? 1 : 0;
    if (v is num && column != 'id') return v.toInt();
    return v;
  }

  /// `updated_at` of a remote row in unix seconds, for last-write-wins.
  static int remoteUpdatedAt(RemoteRow r) =>
      _in('updated_at', r['updated_at'])! as int;
}
