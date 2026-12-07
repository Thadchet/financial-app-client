import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/period.dart';
import '../../ui/tokens.dart';
import '../settings/settings_providers.dart';
import '../settings/settings_sheets.dart';
import 'auth_service.dart';
import 'onboarding.dart';

/// Design frame: A3 ตั้งค่าครั้งแรก. Shown once after A1; the router moves
/// on when setup is finished or skipped.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _name = TextEditingController();
  int _cycleStartDay = minCycleStartDay;
  bool _merge = true;
  bool _busy = false;

  final _subs = <ProviderSubscription<Object?>>[];
  bool _namePrefilled = false;
  bool _dayPrefilled = false;

  @override
  void initState() {
    super.initState();
    // Prefill from what we already know (Google name, earlier settings),
    // once, unless the user started typing first. listenManual rather than
    // reading `.future`: Riverpod pauses providers nobody listens to.
    _subs.add(
      ref.listenManual<AsyncValue<String?>>(displayNameProvider, (_, next) {
        if (_namePrefilled || !next.hasValue) return;
        _namePrefilled = true;
        final v = next.value;
        if (v != null && _name.text.isEmpty) _name.text = v;
      }, fireImmediately: true),
    );
    _subs.add(
      ref.listenManual<AsyncValue<int>>(cycleStartDayProvider, (_, next) {
        if (_dayPrefilled || !next.hasValue) return;
        _dayPrefilled = true;
        _cycleStartDay = next.requireValue;
        if (mounted) setState(() {});
      }, fireImmediately: true),
    );
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.close();
    }
    _name.dispose();
    super.dispose();
  }

  bool get _showMerge =>
      (ref.watch(signInModeProvider).value?.hasAccount ?? false) &&
      (ref.watch(localOnlyTransactionCountProvider).value ?? 0) > 0;

  Future<void> _run(Future<void> Function(SetupActions) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action(ref.read(setupActionsProvider));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('บันทึกไม่สำเร็จ ลองอีกครั้ง')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickCycleDay() async {
    final picked = await showCycleDaySheet(context, selected: _cycleStartDay);
    if (picked != null) setState(() => _cycleStartDay = picked);
  }

  Future<void> _pickCurrency() => showCurrencySheet(context);

  @override
  Widget build(BuildContext context) {
    final name = _name.text.trim();
    final localCount = ref.watch(localOnlyTransactionCountProvider).value ?? 0;
    final showMerge = _showMerge;

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _Avatar(name: name),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      name.isEmpty ? 'ยินดีต้อนรับ' : 'ยินดีต้อนรับ, $name',
                      key: const Key('setup-title'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'ตั้งค่าเล็กน้อยก่อนเริ่มใช้งาน แก้ไขภายหลังได้ในหน้าบัญชี',
                      style: TextStyle(fontSize: 15, color: AppColors.muted),
                    ),
                    const SizedBox(height: 28),
                    _Labeled(
                      label: 'ชื่อที่แสดง',
                      child: TextField(
                        key: const Key('setup-name'),
                        controller: _name,
                        maxLength: maxDisplayName,
                        textInputAction: TextInputAction.done,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.ink,
                        ),
                        decoration: _inputDecoration(hint: 'เช่น สมชาย'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _Labeled(
                      label: 'สกุลเงินหลัก',
                      child: _SelectField(
                        text: '฿ บาทไทย (THB)',
                        onTap: _pickCurrency,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _Labeled(
                      label: 'วันเริ่มรอบเดือน',
                      child: _SelectField(
                        key: const Key('setup-cycle'),
                        text: 'วันที่ $_cycleStartDay ของเดือน',
                        onTap: _pickCycleDay,
                      ),
                    ),
                    if (showMerge) ...[
                      const SizedBox(height: 28),
                      _MergeCard(
                        count: localCount,
                        value: _merge,
                        onChanged: (v) => setState(() => _merge = v),
                      ),
                    ],
                    const Spacer(),
                    const SizedBox(height: 28),
                    SizedBox(
                      height: 54,
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _run(
                                (a) => a.finish(
                                  SetupValues(
                                    displayName: name,
                                    cycleStartDay: _cycleStartDay,
                                    mergeLocalData: showMerge ? _merge : null,
                                  ),
                                ),
                              ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('เริ่มใช้งาน'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 54,
                      child: TextButton(
                        onPressed: _busy ? null : () => _run((a) => a.skip()),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.muted,
                          shape: const StadiumBorder(),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('ข้ามไปก่อน'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _inputDecoration({String? hint}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: AppColors.line),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 15, color: AppColors.muted),
    counterText: '',
    filled: true,
    fillColor: AppColors.surface,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: const BorderSide(color: AppColors.accent),
    ),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 64,
      height: 64,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.accent,
        shape: BoxShape.circle,
      ),
      child: name.isEmpty
          ? const Icon(LucideIcons.user, size: 28, color: Colors.white)
          : Text(
              name.characters.first,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
    );
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }
}

class _SelectField extends StatelessWidget {
  const _SelectField({super.key, required this.text, required this.onTap});

  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        child: SizedBox(
          height: 50,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(fontSize: 15, color: AppColors.ink),
                  ),
                ),
                const Icon(
                  LucideIcons.chevronDown,
                  size: 18,
                  color: AppColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MergeCard extends StatelessWidget {
  const _MergeCard({
    required this.count,
    required this.value,
    required this.onChanged,
  });

  final int count;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            LucideIcons.cloudUpload,
            size: 20,
            color: AppColors.accent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'พบ $count รายการในเครื่องนี้',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value
                      ? 'รายการที่จดไว้ก่อนล็อกอินจะถูกย้ายเข้าบัญชีของคุณ'
                      : 'รายการที่จดไว้ก่อนล็อกอินจะอยู่ในเครื่องนี้เท่านั้น',
                  style: const TextStyle(fontSize: 14, color: AppColors.accent),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Switch(
            key: const Key('setup-merge'),
            value: value,
            onChanged: onChanged,
            activeTrackColor: AppColors.accent,
            activeThumbColor: Colors.white,
          ),
        ],
      ),
    );
  }
}
