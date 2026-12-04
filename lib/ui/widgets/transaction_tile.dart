import 'package:flutter/material.dart';

import '../../core/date_th.dart';
import '../../core/money.dart';
import '../../db/database.dart';
import '../../features/transactions/transaction_repository.dart';
import '../icons.dart';
import '../tokens.dart';

/// Design component: "Transaction Row".
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.item,
    required this.now,
    this.meta,
    this.onTap,
  });

  final TransactionWithCategory item;
  final DateTime now;

  /// Replaces the default "หมวด · เวลา" subtitle (e.g. inside day groups,
  /// where the day is already shown).
  final String? meta;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tx = item.tx;
    final isExpense = tx.kind == EntryKind.expense;
    final fg = isExpense ? AppColors.expense : AppColors.accent;
    final bg = isExpense ? AppColors.expenseSoft : AppColors.accentSoft;
    final title = tx.note.isNotEmpty ? tx.note : item.category.name;
    final when = transactionWhenTh(
      occurredOn: tx.occurredOn,
      createdAt: tx.createdAt,
      now: now,
    );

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
                color: bg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(iconFor(item.category.icon), size: 20, color: fg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    meta ?? '${item.category.name} · $when',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              formatSignedThb(Satang(tx.amount), isExpense: isExpense),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
