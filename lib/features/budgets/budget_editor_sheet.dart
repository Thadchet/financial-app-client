import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/money.dart';
import '../../db/database.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import '../categories/category_repository.dart';
import '../settings/settings_providers.dart';
import 'budget_repository.dart';
import 'budget_widgets.dart';
import '../../ui/theme.dart';
import '../../l10n/strings.dart';

/// Design frame B2 ตั้งงบประมาณ, as a sheet. Opens on [existing] to edit it,
/// or blank (optionally on [categoryId]) to add one. Returns the budget id
/// when saved.
///
/// MVP: one monthly budget per category or overall, following the user's
/// cycle start day. The design's period switch, rollover and alert options
/// come later.
Future<String?> showBudgetEditor(
  BuildContext context, {
  BudgetLine? existing,
  String? categoryId,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.bg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (_) => _BudgetEditor(
      existing: existing,
      categoryId: existing?.category?.id ?? categoryId,
    ),
  );
}

class _BudgetEditor extends ConsumerStatefulWidget {
  const _BudgetEditor({this.existing, this.categoryId});

  final BudgetLine? existing;
  final String? categoryId;

  @override
  ConsumerState<_BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends ConsumerState<_BudgetEditor> {
  late final _amount = TextEditingController(
    text: widget.existing == null ? '' : _plain(widget.existing!.amount),
  );

  /// Selected target: a category id, or null for the overall budget.
  late String? _categoryId = widget.categoryId;
  Satang? _average;
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  static String _plain(Satang s) => s.value % 100 == 0
      ? '${s.value ~/ 100}'
      : (s.value / 100).toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    _loadTarget(prefill: !_isEdit);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  /// Fetches the 3-cycle average for the target and, when picking a target
  /// that already has a budget, its amount.
  Future<void> _loadTarget({required bool prefill}) async {
    final repo = ref.read(budgetRepositoryProvider);
    final cycle = ref.read(currentCycleProvider);
    final startDay = ref.read(cycleStartDayProvider).value;
    final target = _categoryId;
    if (prefill) {
      final current = await repo.forCategory(target);
      if (!mounted || target != _categoryId) return;
      _amount.text = current == null ? '' : _plain(Satang(current.amount));
    }
    if (cycle == null || startDay == null) return;
    final avg = await repo.averageSpend(target, cycle, startDay);
    if (mounted && target == _categoryId) setState(() => _average = avg);
  }

  Future<void> _pickTarget(List<CategoryRow> categories) async {
    final picked = await showModalBottomSheet<_Target>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.card),
        ),
      ),
      builder: (context) => _TargetList(categories: categories),
    );
    if (picked == null || picked.categoryId == _categoryId) return;
    setState(() {
      _categoryId = picked.categoryId;
      _average = null;
      _error = null;
    });
    await _loadTarget(prefill: true);
  }

  Future<void> _save() async {
    final amount = Satang.tryParse(_amount.text);
    if (amount == null || amount.value <= 0) {
      setState(() => _error = tr.enterLimitAboveZero);
      return;
    }
    setState(() => _saving = true);
    try {
      final id = await ref
          .read(budgetRepositoryProvider)
          .set(_categoryId, amount);
      if (mounted) Navigator.of(context).pop(id);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final line = widget.existing!;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(budgetRepositoryProvider);
    await repo.delete(line.id);
    if (mounted) Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(tr.deletedName(_targetName(line.category))),
        persist: false,
        action: SnackBarAction(
          label: tr.undo,
          onPressed: () => repo.restore(line.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        ref.watch(categoriesByKindProvider(EntryKind.expense)).value ??
        const <CategoryRow>[];
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    const label = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: AppColors.muted,
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isEdit ? tr.editBudget : tr.newBudget,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 20),
            Text(tr.categories_, style: label),
            const SizedBox(height: 8),
            _TargetTile(
              category: category,
              isTotal: _categoryId == null,
              onTap: _isEdit ? null : () => _pickTarget(categories),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.list),
              ),
              child: Column(
                children: [
                  Text(
                    tr.monthlyLimit,
                    style: TextStyle(fontSize: 13, color: AppColors.muted),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const Text(
                        '฿',
                        style: TextStyle(fontSize: 26, color: AppColors.muted),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: IntrinsicWidth(
                          child: TextField(
                            key: const Key('budget-amount'),
                            controller: _amount,
                            autofocus: !_isEdit,
                            textAlign: TextAlign.center,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            onChanged: (_) {
                              if (_error != null) setState(() => _error = null);
                            },
                            onSubmitted: (_) => _save(),
                            style: const TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: const TextStyle(color: AppColors.line),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_error case final e?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        e,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.expense,
                        ),
                      ),
                    ),
                  if (_average case final avg? when avg.value > 0)
                    _Suggestion(
                      average: avg,
                      onTap: () => setState(() {
                        _amount.text = _plain(avg);
                        _error = null;
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr.budgetResetsHelp,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontFamily: appFontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(tr.saveBudget),
              ),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: _saving ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: AppColors.expense),
                child: Text(tr.deleteBudget),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

String _targetName(CategoryRow? c) =>
    c == null ? tr.totalBudget : tr.budgetFor(c.name);

class _Target {
  const _Target(this.categoryId);

  final String? categoryId;
}

class _TargetTile extends StatelessWidget {
  const _TargetTile({
    required this.category,
    required this.isTotal,
    required this.onTap,
  });

  final CategoryRow? category;
  final bool isTotal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = category == null ? AppColors.accent : Color(category!.color);
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: const Key('budget-target'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              BudgetIconBox(
                icon: category == null
                    ? LucideIcons.wallet
                    : iconFor(category!.icon),
                color: color,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTotal ? tr.totalMonthBudget : category?.name ?? '—',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      isTotal
                          ? tr.countsAllExpenses
                          : onTap == null
                          ? tr.categoryBudget
                          : tr.orPickTotal,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              if (onTap != null)
                const Icon(
                  LucideIcons.chevronDown,
                  size: 18,
                  color: AppColors.muted,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetList extends StatelessWidget {
  const _TargetList({required this.categories});

  final List<CategoryRow> categories;

  @override
  Widget build(BuildContext context) {
    Widget row(CategoryRow? c) => ListTile(
      leading: BudgetIconBox(
        icon: c == null ? LucideIcons.wallet : iconFor(c.icon),
        color: c == null ? AppColors.accent : Color(c.color),
      ),
      title: Text(c == null ? tr.totalMonthBudget : c.name),
      onTap: () => Navigator.of(context).pop(_Target(c?.id)),
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              tr.setBudgetFor,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          row(null),
          for (final c in categories) row(c),
        ],
      ),
    );
  }
}

class _Suggestion extends StatelessWidget {
  const _Suggestion({required this.average, required this.onTap});

  final Satang average;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.accentSoft,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        key: const Key('budget-suggestion'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            tr.avgSuggestion(formatThb(average, compact: true)),
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.accent,
            ),
          ),
        ),
      ),
    );
  }
}
