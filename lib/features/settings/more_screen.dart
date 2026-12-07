import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/date_th.dart';
import '../../router/router.dart';
import '../../sync/sync_controller.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets/confirm_dialog.dart';
import '../auth/auth_service.dart';
import '../auth/sign_in_buttons.dart';
import 'account_actions.dart';
import 'settings_providers.dart';
import 'settings_sheets.dart';

const _chevron = Color(0xFFB6BBC4);

/// Design frame: 05 บัญชีของฉัน (A4), the fourth tab.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(signInModeProvider).value?.hasAccount ?? false;
    final cycleDay = ref.watch(cycleStartDayProvider).value;
    final bottomInset = MediaQuery.paddingOf(context).bottom + 96;

    void toast(String message) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    void soon() => toast('ฟีเจอร์นี้จะมาในเวอร์ชันถัดไป');

    Future<void> signIn() async {
      final method = await showModalBottomSheet<SignInMode>(
        context: context,
        useRootNavigator: true,
        backgroundColor: AppColors.surface,
        showDragHandle: true,
        builder: (_) => const _SignInSheet(),
      );
      if (method == null) return;
      final actions = ref.read(authActionsProvider);
      try {
        await (method == SignInMode.apple
            ? actions.signInWithApple()
            : actions.signInWithGoogle());
      } on AuthNotConfigured {
        toast('ยังเข้าสู่ระบบไม่ได้ในเวอร์ชันนี้');
      } catch (_) {
        toast('เข้าสู่ระบบไม่สำเร็จ ลองอีกครั้ง');
      }
    }

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'บัญชีของฉัน',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _ProfileCard(onTap: () => _editName(context, ref)),
            const SizedBox(height: 12),
            _SyncCard(
              signedIn: signedIn,
              onAction: signedIn
                  ? () async {
                      final c = ref.read(syncControllerProvider.notifier);
                      if (ref.read(syncControllerProvider) == SyncPhase.off) {
                        toast('ยังซิงก์ไม่ได้ในเวอร์ชันนี้');
                      } else if (!await c.syncNow()) {
                        toast(
                          'ซิงก์ไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง',
                        );
                      }
                    }
                  : signIn,
            ),
            _Section(
              title: 'การตั้งค่า',
              rows: [
                _Row(
                  icon: LucideIcons.coins,
                  label: 'สกุลเงิน',
                  value: 'THB',
                  onTap: () => showCurrencySheet(context),
                ),
                _Row(
                  key: const Key('account-cycle'),
                  icon: LucideIcons.calendarRange,
                  label: 'วันเริ่มรอบเดือน',
                  value: cycleDay == null ? null : 'วันที่ $cycleDay',
                  onTap: () async {
                    if (cycleDay == null) return;
                    final picked = await showCycleDaySheet(
                      context,
                      selected: cycleDay,
                    );
                    if (picked != null && picked != cycleDay) {
                      await ref
                          .read(accountActionsProvider)
                          .setCycleStartDay(picked);
                    }
                  },
                ),
                _Row(
                  icon: LucideIcons.wallet,
                  label: 'บัญชีและกระเป๋าเงิน',
                  onTap: () => context.push(Routes.accounts),
                ),
                _Row(
                  icon: LucideIcons.tags,
                  label: 'หมวดหมู่',
                  onTap: () => context.push(Routes.categories),
                ),
                _Row(
                  icon: LucideIcons.bell,
                  label: 'การแจ้งเตือน',
                  value: 'เร็วๆ นี้',
                  onTap: soon,
                ),
              ],
            ),
            _Section(
              title: 'ข้อมูลและความปลอดภัย',
              rows: [
                _Row(
                  icon: LucideIcons.download,
                  label: 'ส่งออกข้อมูล (CSV)',
                  value: 'เร็วๆ นี้',
                  onTap: soon,
                ),
                if (signedIn)
                  _Row(
                    icon: LucideIcons.smartphone,
                    label: 'อุปกรณ์ที่เข้าสู่ระบบ',
                    onTap: ref.read(syncBackendProvider) == null
                        ? () => toast('ยังไม่พร้อมใช้งานในเวอร์ชันนี้')
                        : () => context.push(Routes.devices),
                  ),
                _Row(
                  icon: LucideIcons.lock,
                  label: 'ล็อกแอปด้วย Face ID',
                  value: 'เร็วๆ นี้',
                  onTap: soon,
                ),
              ],
            ),
            _Section(
              title: 'บัญชี',
              rows: [
                if (signedIn)
                  _Row(
                    icon: LucideIcons.logOut,
                    label: 'ออกจากระบบ',
                    chevron: false,
                    onTap: () => _signOut(context, ref),
                  )
                else
                  _Row(
                    icon: LucideIcons.logIn,
                    label: 'เข้าสู่ระบบ',
                    chevron: false,
                    onTap: signIn,
                  ),
                _Row(
                  icon: LucideIcons.trash2,
                  label: signedIn
                      ? 'ลบบัญชีและข้อมูลทั้งหมด'
                      : 'ลบข้อมูลทั้งหมด',
                  color: AppColors.expense,
                  chevron: false,
                  onTap: () => _deleteAll(context, ref, signedIn: signedIn),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final current = ref.read(displayNameProvider).value ?? '';
    final name = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (_) => _NameSheet(initial: current),
    );
    if (name != null) await ref.read(accountActionsProvider).rename(name);
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final pending = ref.read(pendingSyncCountProvider).value ?? 0;
    final ok = await confirmDestructive(
      context,
      title: 'ออกจากระบบ?',
      body: pending > 0
          ? 'ข้อมูลในเครื่องนี้จะถูกล้าง มี $pending รายการที่ยังไม่ได้ซิงก์และจะหายไป'
          : 'ข้อมูลในเครื่องนี้จะถูกล้าง เข้าสู่ระบบอีกครั้งเพื่อดึงข้อมูลกลับมา',
      action: 'ออกจากระบบ',
    );
    if (ok) await ref.read(accountActionsProvider).signOut();
  }

  Future<void> _deleteAll(
    BuildContext context,
    WidgetRef ref, {
    required bool signedIn,
  }) async {
    final first = await confirmDestructive(
      context,
      title: signedIn ? 'ลบบัญชีและข้อมูลทั้งหมด?' : 'ลบข้อมูลทั้งหมด?',
      body: signedIn
          ? 'บัญชีจะถูกลบจากเซิร์ฟเวอร์ พร้อมรายการ หมวดหมู่ และการตั้งค่า'
                'ทั้งหมดในทุกอุปกรณ์ และกู้คืนไม่ได้'
          : 'รายการ หมวดหมู่ และการตั้งค่าทั้งหมดจะถูกลบ และกู้คืนไม่ได้',
      action: 'ดำเนินการต่อ',
    );
    if (!first || !context.mounted) return;
    final second = await confirmDestructive(
      context,
      title: 'ยืนยันอีกครั้ง',
      body: 'ลบแล้วกู้คืนไม่ได้ แอปจะกลับไปหน้าเริ่มต้น',
      action: 'ลบทั้งหมด',
    );
    if (!second) return;
    try {
      await ref.read(accountActionsProvider).deleteAll();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'ลบข้อมูลบนเซิร์ฟเวอร์ไม่สำเร็จ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง',
            ),
          ),
        );
    }
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(signInModeProvider).value;
    final signedIn = mode?.hasAccount ?? false;
    final name = ref.watch(displayNameProvider).value;
    final email = signedIn ? ref.watch(emailProvider).value : null;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: InkWell(
        key: const Key('account-profile'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
                child: name == null
                    ? const Icon(
                        LucideIcons.user,
                        size: 22,
                        color: Colors.white,
                      )
                    : Text(
                        name.characters.first,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name ?? 'ตั้งชื่อของคุณ',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: name == null ? AppColors.muted : AppColors.ink,
                      ),
                    ),
                    if (email != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (mode == SignInMode.apple)
                            const Icon(
                              Icons.apple,
                              size: 13,
                              color: AppColors.ink,
                            )
                          else if (signedIn)
                            const Text(
                              'G',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF4285F4),
                              ),
                            )
                          else
                            const Icon(
                              LucideIcons.hardDrive,
                              size: 11,
                              color: AppColors.muted,
                            ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              switch (mode) {
                                SignInMode.google => 'เชื่อมต่อกับ Google',
                                SignInMode.apple => 'เชื่อมต่อกับ Apple',
                                _ => 'ใช้งานแบบไม่ล็อกอิน',
                              },
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                LucideIcons.chevronRight,
                size: 20,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SyncCard extends ConsumerWidget {
  const _SyncCard({required this.signedIn, required this.onAction});

  final bool signedIn;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = signedIn ? ref.watch(pendingSyncCountProvider).value : null;
    final phase = ref.watch(syncControllerProvider);
    final last = ref.watch(lastSyncAtProvider).value;
    final (icon, text, action) = signedIn
        ? switch (phase) {
            SyncPhase.syncing => (
              LucideIcons.refreshCw,
              'กำลังซิงก์…',
              'ซิงก์ตอนนี้',
            ),
            SyncPhase.failed => (
              LucideIcons.cloudOff,
              'ซิงก์ไม่สำเร็จ จะลองใหม่อัตโนมัติ',
              'ลองอีกครั้ง',
            ),
            _ when (pending ?? 0) > 0 => (
              LucideIcons.cloudUpload,
              'รอซิงก์ $pending รายการ',
              'ซิงก์ตอนนี้',
            ),
            _ => (
              LucideIcons.cloudCheck,
              last == null ? 'ซิงก์ครบแล้ว' : 'ซิงก์ล่าสุด ${timeTh(last)}',
              'ซิงก์ตอนนี้',
            ),
          }
        : (
            LucideIcons.hardDrive,
            'ข้อมูลเก็บในเครื่องนี้เท่านั้น',
            'เข้าสู่ระบบ',
          );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              key: const Key('account-sync'),
              style: const TextStyle(fontSize: 14, color: AppColors.accent),
            ),
          ),
          TextButton(
            onPressed: phase == SyncPhase.syncing ? null : onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.accent,
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Text(action),
          ),
        ],
      ),
    );
  }
}

/// Picks Apple or Google for a guest signing in from the account screen.
class _SignInSheet extends StatelessWidget {
  const _SignInSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'เข้าสู่ระบบเพื่อสำรองและซิงก์ข้อมูล',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            AppleSignInButton(
              busy: false,
              onPressed: () => Navigator.of(context).pop(SignInMode.apple),
            ),
            const SizedBox(height: 12),
            GoogleSignInButton(
              busy: false,
              onPressed: () => Navigator.of(context).pop(SignInMode.google),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, color: AppColors.muted),
            ),
          ),
          Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.list),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 50, color: AppColors.line),
                  rows[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.value,
    this.color = AppColors.ink,
    this.chevron = true,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Color color;
  final bool chevron;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 15, color: color),
                ),
              ),
              if (value != null)
                Text(
                  value!,
                  style: const TextStyle(fontSize: 15, color: AppColors.muted),
                ),
              if (chevron) ...[
                const SizedBox(width: 6),
                const Icon(LucideIcons.chevronRight, size: 18, color: _chevron),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.initial});

  final String initial;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _name = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.line),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'ชื่อที่แสดง',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('account-name'),
              controller: _name,
              autofocus: true,
              maxLength: maxDisplayName,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => Navigator.of(context).pop(_name.text),
              decoration: InputDecoration(
                hintText: 'เช่น สมชาย',
                counterText: '',
                filled: true,
                fillColor: AppColors.surface,
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: const BorderSide(color: AppColors.accent),
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 50,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(_name.text),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  shape: const StadiumBorder(),
                ),
                child: const Text('บันทึก'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
