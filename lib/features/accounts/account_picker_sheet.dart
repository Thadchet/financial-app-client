import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../db/database.dart';
import '../../router/router.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import '../../ui/widgets/dashed_border.dart';
import 'account_editor_sheet.dart';
import 'account_repository.dart';
import '../../l10n/strings.dart';

/// Design frame: 02b เลือกบัญชี/กระเป๋าเงิน (overlay on 02 เพิ่มรายการ).
/// Returns the picked account id, or null if dismissed.
Future<String?> showAccountPicker(
  BuildContext context, {
  required EntryKind kind,
  required String? selectedId,
}) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    barrierColor: const Color(0x8014171C),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AccountPickerSheet(kind: kind, selectedId: selectedId),
  );
}

List<(String, Set<AccountType>)> get _groups => [
  (tr.cashAndWallets, {AccountType.cash, AccountType.ewallet}),
  (tr.bankAccount, {AccountType.bank}),
  (tr.creditCard, {AccountType.credit}),
];

class _AccountPickerSheet extends ConsumerWidget {
  const _AccountPickerSheet({required this.kind, required this.selectedId});

  final EntryKind kind;
  final String? selectedId;

  /// Closes the sheet first: a pushed page would otherwise open beneath it.
  void _manage(BuildContext context) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(Routes.accounts);
  }

  /// A new account is selected right away.
  Future<void> _add(BuildContext context) async {
    final id = await showAccountEditor(context);
    if (id != null && context.mounted) Navigator.of(context).pop(id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsWithBalanceProvider).value ?? const [];
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      kind == EntryKind.expense
                          ? tr.payFromWhich
                          : tr.receiveIntoWhich,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('accounts-manage'),
                    onTap: () => _manage(context),
                    child: Text(
                      tr.manage,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              for (final (title, types) in _groups)
                if (accounts.any((a) => types.contains(a.account.type))) ...[
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final a in accounts.where(
                    (a) => types.contains(a.account.type),
                  ))
                    _AccountTile(
                      item: a,
                      selected: a.account.id == selectedId,
                      onTap: () => Navigator.of(context).pop(a.account.id),
                    ),
                ],
              const SizedBox(height: 16),
              DashedBorder(
                color: AppColors.muted,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _add(context),
                  child: SizedBox(
                    height: 50,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.plus, size: 18, color: AppColors.ink),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            tr.addAccountCardWallet,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final AccountWithBalance item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(item.account.color);
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? AppColors.accentSoft : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: selected
              ? const BorderSide(color: AppColors.accent)
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    iconFor(item.account.icon),
                    size: 18,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.account.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        accountBalanceLabel(item),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    LucideIcons.circleCheck,
                    size: 20,
                    color: AppColors.accent,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
