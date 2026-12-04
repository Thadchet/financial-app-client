import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/date_th.dart';
import '../../db/database.dart';
import '../../router/router.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets/dashed_border.dart';
import '../accounts/account_picker_sheet.dart';
import '../accounts/account_repository.dart';
import '../categories/category_editor_sheet.dart';
import '../categories/category_repository.dart';
import 'add_transaction_controller.dart';
import 'transaction_repository.dart';

/// Design frame: 02 เพิ่มรายการ. With [editId] the same form edits an
/// existing transaction and offers delete.
class AddTransactionScreen extends ConsumerWidget {
  const AddTransactionScreen({super.key, this.editId});

  final String? editId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(addTransactionControllerProvider(editId));
    return Scaffold(
      body: SafeArea(
        child: switch (async) {
          AsyncData(:final value) => _Form(editId: editId, state: value),
          AsyncError() => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: _TopBar(
                  title: editId == null ? 'เพิ่มรายการ' : 'แก้ไขรายการ',
                ),
              ),
              const Expanded(
                child: Center(
                  child: Text(
                    'ไม่พบรายการนี้',
                    style: TextStyle(fontSize: 15, color: AppColors.muted),
                  ),
                ),
              ),
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _Form extends ConsumerWidget {
  const _Form({required this.editId, required this.state});

  final String? editId;
  final AddTransactionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEdit = editId != null;
    final ctrl = ref.read(addTransactionControllerProvider(editId).notifier);
    final accounts = ref.watch(accountsWithBalanceProvider).value ?? const [];
    final lastUsedId = ref.watch(lastUsedAccountIdProvider).value;
    final picked = state.accountId;
    // An entry whose account was removed later keeps that account when
    // edited, instead of silently moving to another one.
    final removed =
        picked != null && !accounts.any((a) => a.account.id == picked)
        ? ref.watch(accountByIdProvider(picked)).value
        : null;
    final account = removed != null
        ? null
        : resolveAccount(accounts, picked ?? lastUsedId);
    final accountId = removed?.id ?? account?.account.id;
    final canSave = state.canSave(resolvedAccountId: accountId);
    final tone = _Tone.of(state.kind);

    Future<void> save() async {
      final saved = await ctrl.save(resolvedAccountId: accountId);
      if (saved && context.mounted) Navigator.of(context).pop(true);
    }

    Future<void> delete() async {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('ลบรายการนี้?'),
          content: const Text('ยอดเงินในบัญชีและรายงานจะถูกคำนวณใหม่'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('ยกเลิก'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.expense),
              child: const Text('ลบ'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      // Grab what the snackbar needs before this screen goes away.
      final messenger = ScaffoldMessenger.of(context);
      final repo = ref.read(transactionRepositoryProvider);
      final id = editId!;
      await ctrl.delete();
      if (context.mounted) Navigator.of(context).pop(true);
      messenger.showSnackBar(
        SnackBar(
          content: const Text('ลบรายการแล้ว'),
          // Snackbars with an action stay up until dismissed by default.
          persist: false,
          action: SnackBarAction(
            label: 'เลิกทำ',
            onPressed: () => repo.restore(id),
          ),
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              _TopBar(
                title: isEdit ? 'แก้ไขรายการ' : 'เพิ่มรายการ',
                onDelete: isEdit ? delete : null,
              ),
              const SizedBox(height: 24),
              _KindToggle(kind: state.kind, onChanged: ctrl.setKind),
              const SizedBox(height: 24),
              _AmountInput(
                initialValue: state.amountText,
                autofocus: !isEdit,
                onChanged: ctrl.setAmountText,
              ),
              const SizedBox(height: 24),
              _CategorySection(
                kind: state.kind,
                selectedId: state.categoryId,
                tone: tone,
                onSelect: ctrl.selectCategory,
              ),
              const SizedBox(height: 24),
              _Fields(
                date: state.date,
                accountName: removed?.name ?? account?.account.name ?? '—',
                initialNote: state.note,
                onPickDate: () async {
                  final now = DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: state.date,
                    firstDate: DateTime(now.year - 5),
                    lastDate: now,
                  );
                  if (picked != null) ctrl.setDate(picked);
                },
                onPickAccount: () async {
                  final id = await showAccountPicker(
                    context,
                    kind: state.kind,
                    selectedId: accountId,
                  );
                  if (id != null) ctrl.selectAccount(id);
                },
                onNoteChanged: ctrl.setNote,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              onPressed: canSave ? save : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                disabledBackgroundColor: AppColors.line,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: state.saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(isEdit ? 'บันทึกการแก้ไข' : 'บันทึกรายการ'),
            ),
          ),
        ),
      ],
    );
  }
}

/// Picks the explicitly chosen / last used account if it still exists,
/// otherwise the first one.
AccountWithBalance? resolveAccount(
  List<AccountWithBalance> accounts,
  String? preferredId,
) {
  if (accounts.isEmpty) return null;
  return accounts.firstWhere(
    (a) => a.account.id == preferredId,
    orElse: () => accounts.first,
  );
}

/// Selected-state colors: orange for expense, green for income.
class _Tone {
  const _Tone(this.fg, this.bg);
  final Color fg;
  final Color bg;

  static _Tone of(EntryKind kind) => kind == EntryKind.expense
      ? const _Tone(AppColors.expense, AppColors.expenseSoft)
      : const _Tone(AppColors.accent, AppColors.accentSoft);
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, this.onDelete});

  final String title;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          child: IconButton(
            tooltip: 'ปิด',
            icon: const Icon(LucideIcons.x, size: 20, color: AppColors.ink),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
        if (onDelete == null)
          const SizedBox(width: 48)
        else
          Material(
            color: AppColors.surface,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: 'ลบรายการ',
              icon: const Icon(
                LucideIcons.trash2,
                size: 20,
                color: AppColors.expense,
              ),
              onPressed: onDelete,
            ),
          ),
      ],
    );
  }
}

class _KindToggle extends StatelessWidget {
  const _KindToggle({required this.kind, required this.onChanged});

  final EntryKind kind;
  final ValueChanged<EntryKind> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(EntryKind k, String label) {
      final selected = k == kind;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(k),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? AppColors.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? _Tone.of(k).fg : AppColors.muted,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.line,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          seg(EntryKind.expense, 'รายจ่าย'),
          seg(EntryKind.income, 'รายรับ'),
        ],
      ),
    );
  }
}

class _AmountInput extends StatelessWidget {
  const _AmountInput({
    required this.initialValue,
    required this.autofocus,
    required this.onChanged,
  });

  final String initialValue;
  final bool autofocus;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'จำนวนเงิน',
          style: TextStyle(fontSize: 14, color: AppColors.muted),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              '฿',
              style: TextStyle(fontSize: 28, color: AppColors.muted),
            ),
            const SizedBox(width: 6),
            IntrinsicWidth(
              child: TextFormField(
                key: const Key('amount'),
                initialValue: initialValue,
                autofocus: autofocus,
                onChanged: onChanged,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [_AmountFormatter()],
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 52,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                  height: 1.2,
                ),
                decoration: const InputDecoration.collapsed(
                  hintText: '0',
                  hintStyle: TextStyle(color: AppColors.line),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Up to 9 integer digits and 2 decimals. Rejects anything else.
class _AmountFormatter extends TextInputFormatter {
  static final _valid = RegExp(r'^\d{0,9}(\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(',', '.');
    if (!_valid.hasMatch(text)) return oldValue;
    return newValue.copyWith(text: text);
  }
}

class _CategorySection extends ConsumerWidget {
  const _CategorySection({
    required this.kind,
    required this.selectedId,
    required this.tone,
    required this.onSelect,
  });

  final EntryKind kind;
  final String? selectedId;
  final _Tone tone;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories =
        ref.watch(categoriesByKindProvider(kind)).value ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'หมวดหมู่',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            GestureDetector(
              onTap: () => context.push(Routes.categoriesFor(kind)),
              child: const Text(
                'จัดการ',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 72,
          ),
          itemCount: categories.length + 1,
          itemBuilder: (context, i) {
            if (i == categories.length) {
              return _NewCategoryTile(
                onTap: () async {
                  final id = await showCategoryEditor(context, kind: kind);
                  if (id != null) onSelect(id);
                },
              );
            }
            final c = categories[i];
            return _CategoryTile(
              category: c,
              selected: c.id == selectedId,
              tone: tone,
              onTap: () => onSelect(c.id),
            );
          },
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.selected,
    required this.tone,
    required this.onTap,
  });

  final CategoryRow category;
  final bool selected;
  final _Tone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      label: category.name,
      excludeSemantics: true,
      child: Material(
        color: selected ? tone.bg : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: selected ? BorderSide(color: tone.fg) : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                iconFor(category.icon),
                size: 22,
                color: selected ? tone.fg : AppColors.ink,
              ),
              const SizedBox(height: 6),
              Text(
                category.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? tone.fg : AppColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewCategoryTile extends StatelessWidget {
  const _NewCategoryTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DashedBorder(
      color: AppColors.muted,
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(LucideIcons.plus, size: 22, color: AppColors.muted),
              SizedBox(height: 6),
              Text(
                'เพิ่มหมวด',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fields extends StatelessWidget {
  const _Fields({
    required this.date,
    required this.accountName,
    required this.initialNote,
    required this.onPickDate,
    required this.onPickAccount,
    required this.onNoteChanged,
  });

  final DateTime date;
  final String accountName;
  final String initialNote;
  final VoidCallback onPickDate;
  final VoidCallback onPickAccount;
  final ValueChanged<String> onNoteChanged;

  static const _valueStyle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.list),
      ),
      child: Column(
        children: [
          _FieldRow(
            icon: LucideIcons.calendar,
            label: 'วันที่',
            onTap: onPickDate,
            child: Text(
              relativeDayLabelTh(date, now: DateTime.now()),
              style: _valueStyle,
            ),
          ),
          const Divider(height: 1),
          _FieldRow(
            icon: LucideIcons.wallet,
            label: 'บัญชี',
            onTap: onPickAccount,
            child: Text(accountName, style: _valueStyle),
          ),
          const Divider(height: 1),
          _FieldRow(
            icon: LucideIcons.pencilLine,
            label: 'บันทึก',
            child: TextFormField(
              key: const Key('note'),
              initialValue: initialNote,
              onChanged: onNoteChanged,
              textAlign: TextAlign.end,
              maxLength: 120,
              style: _valueStyle,
              decoration: const InputDecoration.collapsed(
                hintText: 'เพิ่มโน้ต (ไม่บังคับ)',
                hintStyle: TextStyle(fontSize: 15, color: AppColors.muted),
              ).copyWith(counterText: ''),
            ),
          ),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({
    required this.icon,
    required this.label,
    required this.child,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.muted),
            const SizedBox(width: 12),
            Text(
              label,
              style: const TextStyle(fontSize: 15, color: AppColors.muted),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: child),
            ),
          ],
        ),
      ),
    );
  }
}
