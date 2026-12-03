import 'package:supabase_flutter/supabase_flutter.dart';

import 'sync_backend.dart';

/// Supabase project, passed at build time next to the Google client IDs:
/// `flutter run --dart-define-from-file=env.json` (see README).
abstract final class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');

  /// Publishable (`sb_publishable_…`) or legacy anon key. Safe to ship:
  /// row level security guards the data.
  static const publishableKey = String.fromEnvironment('SUPABASE_KEY');

  static bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}

/// [SyncBackend] over the tables in supabase/migrations. Row level security
/// scopes every query to the signed-in user.
class SupabaseSyncBackend implements SyncBackend {
  SupabaseSyncBackend(this._client);

  final SupabaseClient _client;

  @override
  String? get userId => _client.auth.currentUser?.id;

  @override
  Future<List<RemoteRow>> push(SyncTable table, List<RemoteRow> rows) async {
    if (rows.isEmpty) return const [];
    return await _client.from(table.sqlName).upsert(rows).select();
  }

  @override
  Future<List<RemoteRow>> pull(SyncTable table, int afterSeq, int limit) async {
    return await _client
        .from(table.sqlName)
        .select()
        .gt('server_seq', afterSeq)
        .order('server_seq', ascending: true)
        .limit(limit);
  }

  @override
  Future<void> deleteAccount() => _client.rpc<void>('delete_my_account');

  @override
  Future<RemoteRow> checkInDevice({
    required String id,
    required String name,
    required String platform,
  }) async {
    return await _client
        .from('devices')
        .upsert({
          'id': id,
          'name': name,
          'platform': platform,
          'last_seen_at': DateTime.now().toUtc().toIso8601String(),
        })
        .select()
        .single();
  }

  @override
  Future<List<RemoteRow>> listDevices() async {
    return await _client
        .from('devices')
        .select()
        .isFilter('revoked_at', null)
        .order('last_seen_at', ascending: false);
  }

  @override
  Future<void> revokeDevices(List<String> ids) async {
    if (ids.isEmpty) return;
    await _client
        .from('devices')
        .update({'revoked_at': DateTime.now().toUtc().toIso8601String()})
        .inFilter('id', ids);
  }

  @override
  Future<void> signOutOtherSessions() =>
      _client.auth.signOut(scope: SignOutScope.others);

  @override
  Future<void> forgetDevice(String id) =>
      _client.from('devices').delete().eq('id', id);
}
