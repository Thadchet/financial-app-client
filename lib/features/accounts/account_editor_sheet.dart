import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money.dart';
import '../../db/database.dart';
import '../../ui/color_picker.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import 'account_repository.dart';
import '../../ui/theme.dart';
import '../../l10n/strings.dart';

/// "เพิ่มบัญชี / บัตร / e-Wallet" from the 02b picker, or the same sheet
/// prefilled for [existing]. Returns the account id when saved.
Future<String?> showAccountEditor(
  BuildContext context, {
  AccountRow? existing,
}) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (_) => _AccountEditor(existing: existing),
  );
}

/// Opening balance as editable text: 125050 → "1250.50", 0 → "".
String _amountText(int satang) {
  final v = satang.abs();
  if (v == 0) return '';
  return v % 100 == 0
      ? '${v ~/ 100}'
      : '${v ~/ 100}.${(v % 100).toString().padLeft(2, '0')}';
}

class _AccountEditor extends ConsumerStatefulWidget {
  const _AccountEditor({this.existing});

  final AccountRow? existing;

  @override
  ConsumerState<_AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends ConsumerState<_AccountEditor> {
  late AccountType _type = widget.existing?.type ?? AccountType.bank;
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _opening = TextEditingController(
    text: _amountText(widget.existing?.openingBalance ?? 0),
  );
  late int _color = widget.existing?.color ?? categoryColorChoices.first;
  String? _nameError;
  String? _amountError;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;
  bool get _isCredit => _type == AccountType.credit;

  @override
  void dispose() {
    _name.dispose();
    _opening.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = ref.read(accountRepositoryProvider);
    final amount = _opening.text.trim().isEmpty
        ? const Satang(0)
        : Satang.tryParse(_opening.text);
    setState(() => _saving = true);
    try {
      final err = await repo.validateName(
        _name.text,
        exceptId: widget.existing?.id,
      );
      setState(() {
        _nameError = switch (err) {
          null => null,
          AccountNameError.empty => tr.enterAccountName,
          AccountNameError.tooLong => tr.nameTooLong(maxAccountName),
          AccountNameError.duplicate => tr.accountNameTaken,
        };
        _amountError = amount == null ? tr.enterValidAmount : null;
      });
      if (err != null || amount == null) return;

      final draft = AccountDraft(
        type: _type,
        name: _name.text,
        color: _color,
        // A card's outstanding amount lowers the balance.
        openingBalance: _isCredit ? Satang(-amount.value) : amount,
      );
      final String id;
      if (widget.existing case final a?) {
        await repo.update(a.id, draft);
        id = a.id;
      } else {
        id = await repo.add(draft);
      }
      if (mounted) Navigator.of(context).pop(id);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _archive() async {
    final a = widget.existing!;
    final repo = ref.read(accountRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (await repo.activeCount() <= 1) {
      if (!mounted) return;
      // A dialog, not a snackbar: the sheet would cover a snackbar.
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr.cantDeleteAccount),
          content: Text(tr.needOneAccount),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(tr.ok),
            ),
          ],
        ),
      );
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr.deleteAccountNamedQ(a.name)),
        content: Text(tr.deleteAccountKeepsTx),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.expense),
            child: Text(tr.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await repo.archive(a.id);
    if (mounted) Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(tr.accountDeleted(a.name)),
        persist: false,
        action: SnackBarAction(
          label: tr.undo,
          onPressed: () => repo.unarchive(a.id),
        ),
      ),
    );
  }

  InputDecoration _decoration({
    required String hint,
    String? error,
    String? prefix,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(fontSize: 15, color: AppColors.muted),
    prefixIcon: prefix == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(left: 14, right: 6),
            child: Text(
              prefix,
              style: TextStyle(fontSize: 15, color: AppColors.muted),
            ),
          ),
    prefixIconConstraints: const BoxConstraints(),
    counterText: '',
    errorText: error,
    filled: true,
    fillColor: AppColors.bg,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide.none,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final color = userColor(_color);
    final label = TextStyle(fontSize: 13, color: AppColors.muted);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isEdit ? tr.editAccount : tr.addAccount,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            Text(tr.type, style: label),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in AccountType.values)
                  _TypeChip(
                    key: Key('account-type-${t.name}'),
                    type: t,
                    selected: t == _type,
                    color: color,
                    onTap: () => setState(() => _type = t),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(tr.name, style: label),
            const SizedBox(height: 6),
            TextField(
              key: const Key('account-name'),
              controller: _name,
              autofocus: !_isEdit,
              maxLength: maxAccountName,
              textInputAction: TextInputAction.next,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
              style: TextStyle(fontSize: 15, color: AppColors.ink),
              decoration: _decoration(
                hint: switch (_type) {
                  AccountType.cash => tr.hintCash,
                  AccountType.ewallet => tr.hintEwallet,
                  AccountType.bank => tr.hintBank,
                  AccountType.credit => tr.hintCredit,
                },
                error: _nameError,
              ),
            ),
            const SizedBox(height: 14),
            Text(_isCredit ? tr.owedNow : tr.balanceNow, style: label),
            const SizedBox(height: 6),
            TextField(
              key: const Key('account-opening'),
              controller: _opening,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_amountError != null) setState(() => _amountError = null);
              },
              onSubmitted: (_) => _save(),
              style: TextStyle(fontSize: 15, color: AppColors.ink),
              decoration: _decoration(
                hint: '0',
                prefix: '฿',
                error: _amountError,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isCredit ? tr.owedHelp : tr.balanceHelp,
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            Text(tr.color, style: label),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final c in categoryColorChoices)
                  Semantics(
                    button: true,
                    selected: c == _color,
                    child: GestureDetector(
                      key: Key('account-color-${c.toRadixString(16)}'),
                      onTap: () => setState(() => _color = c),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: userColor(c),
                          shape: BoxShape.circle,
                          border: c == _color
                              ? Border.all(color: AppColors.surface, width: 2)
                              : null,
                          boxShadow: c == _color
                              ? [
                                  BoxShadow(
                                    color: userColor(c),
                                    spreadRadius: 2,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    ),
                  ),
                CustomColorSwatch(
                  key: const Key('account-color-custom'),
                  current: _color,
                  isCustom: !categoryColorChoices.contains(_color),
                  onPicked: (c) => setState(() => _color = c),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 46,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentFill,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontFamily: appFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(_isEdit ? tr.save : tr.addAccount),
              ),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: _saving ? null : _archive,
                style: TextButton.styleFrom(foregroundColor: AppColors.expense),
                child: Text(tr.deleteAccount),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({
    super.key,
    required this.type,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final AccountType type;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? softOf(color) : AppColors.bg,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: selected ? color : Colors.transparent),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                iconFor(accountIconFor(type)),
                size: 16,
                color: selected ? color : AppColors.muted,
              ),
              const SizedBox(width: 6),
              Text(
                accountTypeLabel(type),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? color : AppColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
