import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import 'account_editor_sheet.dart';
import 'account_repository.dart';
import '../../l10n/strings.dart';

/// Manage accounts, cards and e-wallets ("จัดการ" in the 02b picker).
class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});

  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  /// Order shown right after a drag, until the DB stream catches up.
  List<AccountWithBalance>? _optimistic;

  Future<void> _reorder(
    List<AccountWithBalance> current,
    int from,
    int to,
  ) async {
    final list = [...current];
    list.insert(to, list.removeAt(from));
    setState(() => _optimistic = list);
    await ref.read(accountRepositoryProvider).reorder([
      for (final a in list) a.account.id,
    ]);
    if (mounted) setState(() => _optimistic = null);
  }

  @override
  Widget build(BuildContext context) {
    final accounts =
        _optimistic ??
        ref.watch(accountsWithBalanceProvider).value ??
        const <AccountWithBalance>[];
    final total = accounts.fold(const Satang(0), (sum, a) => sum + a.balance);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                _CircleButton(
                  icon: LucideIcons.chevronLeft,
                  tooltip: tr.back,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                Expanded(
                  child: Text(
                    tr.accountsAndWallets,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
                _CircleButton(
                  icon: LucideIcons.plus,
                  tooltip: tr.addAccount,
                  onPressed: () => showAccountEditor(context),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.list),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr.totalAllAccounts,
                    style: TextStyle(fontSize: 14, color: AppColors.muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    total.isNegative
                        ? '-${formatThb(Satang(-total.value))}'
                        : formatThb(total),
                    key: const Key('accounts-total'),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: total.isNegative
                          ? AppColors.expense
                          : AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr.afterCardDebt,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.list),
              ),
              child: ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: accounts.length,
                onReorderItem: (from, to) => _reorder(accounts, from, to),
                proxyDecorator: (child, _, _) => Material(
                  color: AppColors.surface,
                  elevation: 4,
                  borderRadius: BorderRadius.circular(12),
                  child: child,
                ),
                itemBuilder: (context, i) {
                  final a = accounts[i];
                  return _AccountRow(
                    key: ValueKey(a.account.id),
                    index: i,
                    item: a,
                    onTap: () =>
                        showAccountEditor(context, existing: a.account),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr.reorderAccountsHelp,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20, color: AppColors.ink),
        onPressed: onPressed,
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    super.key,
    required this.index,
    required this.item,
    required this.onTap,
  });

  final int index;
  final AccountWithBalance item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = item.account;
    final color = Color(a.color);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: softOf(color),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(iconFor(a.icon), size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${accountTypeLabel(a.type)} · ${accountBalanceLabel(item)}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: tr.dragToReorder(a.name),
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(
                    LucideIcons.gripVertical,
                    size: 18,
                    color: Color(0xFFB6BBC4),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
