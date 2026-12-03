import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/date_th.dart';
import '../../db/providers.dart';
import '../../sync/devices.dart';
import '../../sync/sync_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets/confirm_dialog.dart';

/// A4 → อุปกรณ์ที่เข้าสู่ระบบ. Lists the devices signed in to this Google
/// account and signs others out. No design frame; follows the accounts
/// screen layout.
class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  List<DeviceRecord>? _devices;
  String? _thisId;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final backend = ref.read(syncBackendProvider);
    setState(() => _failed = false);
    try {
      if (backend == null) throw StateError('sync not configured');
      final id = await localDeviceId(ref.read(databaseProvider));
      final me = await describeThisDevice();
      // Make sure this device is listed and current.
      await backend.checkInDevice(id: id, name: me.name, platform: me.platform);
      final rows = await backend.listDevices();
      final list = rows.map(DeviceRecord.fromRemote).toList()
        ..sort((a, b) {
          if (a.id == id) return -1;
          if (b.id == id) return 1;
          return b.lastSeenAt.compareTo(a.lastSeenAt);
        });
      if (!mounted) return;
      setState(() {
        _thisId = id;
        _devices = list;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _run(
    Future<void> Function() action, {
    required String done,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      _toast(done);
    } catch (_) {
      _toast('ทำรายการไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _load();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _signOutOne(DeviceRecord d) async {
    final ok = await confirmDestructive(
      context,
      title: 'ออกจากระบบ ${d.name}?',
      body: 'เครื่องนั้นจะส่งข้อมูลที่ค้างอยู่ขึ้นก่อน แล้วออกจากระบบและล้างข้อมูลในเครื่อง เมื่อเชื่อมต่ออินเทอร์เน็ตครั้งถัดไป',
      action: 'ออกจากระบบ',
    );
    if (!ok) return;
    await _run(
      () => ref.read(syncBackendProvider)!.revokeDevices([d.id]),
      done: 'ออกจากระบบ ${d.name} แล้ว',
    );
  }

  Future<void> _signOutOthers(List<DeviceRecord> others) async {
    final ok = await confirmDestructive(
      context,
      title: 'ออกจากระบบอุปกรณ์อื่นทั้งหมด?',
      body:
          'อุปกรณ์อื่น ${others.length} เครื่องจะออกจากระบบทันที '
          'ข้อมูลที่ยังไม่ได้ซิงก์ในเครื่องเหล่านั้นจะหายไป',
      action: 'ออกจากระบบทั้งหมด',
    );
    if (!ok) return;
    final backend = ref.read(syncBackendProvider)!;
    await _run(() async {
      await backend.revokeDevices([for (final d in others) d.id]);
      await backend.signOutOtherSessions();
    }, done: 'ออกจากระบบอุปกรณ์อื่นแล้ว');
  }

  @override
  Widget build(BuildContext context) {
    final devices = _devices;
    final now = ref.watch(clockProvider)();
    final others = [
      for (final d in devices ?? const <DeviceRecord>[])
        if (d.id != _thisId) d,
    ];

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.accent,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            children: [
              Row(
                children: [
                  Material(
                    color: AppColors.surface,
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'กลับ',
                      icon: const Icon(
                        LucideIcons.chevronLeft,
                        size: 20,
                        color: AppColors.ink,
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'อุปกรณ์ที่เข้าสู่ระบบ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
              const SizedBox(height: 24),
              if (devices == null && !_failed)
                const Padding(
                  padding: EdgeInsets.only(top: 48),
                  child: Center(
                    child: CircularProgressIndicator(color: AppColors.accent),
                  ),
                )
              else if (devices == null)
                _LoadError(onRetry: _load)
              else ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.list),
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < devices.length; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            indent: 52,
                            color: AppColors.line,
                          ),
                        _DeviceRow(
                          device: devices[i],
                          current: devices[i].id == _thisId,
                          now: now,
                          onSignOut: _busy || devices[i].id == _thisId
                              ? null
                              : () => _signOutOne(devices[i]),
                        ),
                      ],
                    ],
                  ),
                ),
                if (others.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _signOutOthers(others),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.expense,
                        backgroundColor: AppColors.surface,
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.list),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      child: const Text('ออกจากระบบอุปกรณ์อื่นทั้งหมด'),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'ไม่รู้จักอุปกรณ์ไหน ให้ออกจากระบบเครื่องนั้นได้ทันที',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.device,
    required this.current,
    required this.now,
    required this.onSignOut,
  });

  final DeviceRecord device;
  final bool current;
  final DateTime now;
  final VoidCallback? onSignOut;

  @override
  Widget build(BuildContext context) {
    final icon = device.platform == 'other'
        ? LucideIcons.monitorSmartphone
        : LucideIcons.smartphone;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: current ? AppColors.accentSoft : AppColors.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              size: 20,
              color: current ? AppColors.accent : AppColors.muted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  device.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  current
                      ? 'เครื่องนี้'
                      : lastSeenTh(device.lastSeenAt, now: now),
                  style: TextStyle(
                    fontSize: 12,
                    color: current ? AppColors.accent : AppColors.muted,
                    fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          if (!current)
            TextButton(
              onPressed: onSignOut,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.expense,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: const Text('ออกจากระบบ'),
            ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          const Icon(LucideIcons.cloudOff, size: 32, color: AppColors.muted),
          const SizedBox(height: 12),
          const Text(
            'โหลดรายการอุปกรณ์ไม่ได้\nตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            child: const Text('ลองอีกครั้ง'),
          ),
        ],
      ),
    );
  }
}
