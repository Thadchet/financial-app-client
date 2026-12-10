import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../db/database.dart';
import '../db/providers.dart';
import 'sync_backend.dart';
import '../l10n/strings.dart';

/// One signed-in device of the user (A4 อุปกรณ์ที่เข้าสู่ระบบ).
class DeviceRecord {
  const DeviceRecord({
    required this.id,
    required this.name,
    required this.platform,
    required this.lastSeenAt,
    this.revokedAt,
  });

  factory DeviceRecord.fromRemote(RemoteRow r) => DeviceRecord(
    id: r['id']! as String,
    name: r['name']! as String,
    platform: r['platform']! as String,
    lastSeenAt: DateTime.parse(r['last_seen_at']! as String).toLocal(),
    revokedAt: r['revoked_at'] == null
        ? null
        : DateTime.parse(r['revoked_at']! as String).toLocal(),
  );

  final String id;
  final String name;

  /// 'ios', 'android' or 'other'.
  final String platform;
  final DateTime lastSeenAt;

  /// Signed out from another device; this one leaves on its next check-in.
  final DateTime? revokedAt;
}

/// What this device reports about itself.
class ThisDevice {
  const ThisDevice({required this.name, required this.platform});

  final String name;
  final String platform;
}

/// Model and OS, e.g. "iPhone 17 · iOS 26.1". Falls back to a generic name
/// where the platform plugin is unavailable (tests, desktop).
Future<ThisDevice> describeThisDevice() async =>
    _thisDevice ??= await _describe();
ThisDevice? _thisDevice;

Future<ThisDevice> _describe() async {
  try {
    final info = DeviceInfoPlugin();
    if (Platform.isIOS) {
      final i = await info.iosInfo;
      return ThisDevice(
        name: '${i.modelName} · iOS ${i.systemVersion}',
        platform: 'ios',
      );
    }
    if (Platform.isAndroid) {
      final a = await info.androidInfo;
      final brand = a.manufacturer.isEmpty
          ? ''
          : '${a.manufacturer[0].toUpperCase()}${a.manufacturer.substring(1)} ';
      return ThisDevice(
        name: '$brand${a.model} · Android ${a.version.release}',
        platform: 'android',
      );
    }
  } catch (_) {
    // Plugin missing: fall through.
  }
  return ThisDevice(name: tr.thisDevice, platform: 'other');
}

/// Stable id of this install, created on first use. Cleared with the rest of
/// the local data on sign-out, so the next sign-in is a new device.
Future<String> localDeviceId(AppDatabase db) async {
  final existing = await db.readKv(KvKeys.deviceId);
  if (existing != null) return existing;
  final id = newId();
  await db.writeKv(KvKeys.deviceId, id);
  return id;
}

final localDeviceIdProvider = FutureProvider<String>(
  (ref) => localDeviceId(ref.watch(databaseProvider)),
);
