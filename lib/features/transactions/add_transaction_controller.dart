import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/money.dart';
import '../../db/database.dart';
import 'transaction_repository.dart';

class AddTransactionState {
  const AddTransactionState({
    required this.kind,
    required this.date,
    this.amountText = '',
    this.categoryId,
    this.accountId,
    this.note = '',
    this.saving = false,
  });

  final EntryKind kind;
  final DateTime date;
  final String amountText;
  final String? categoryId;

  /// Explicit pick from the account sheet. When null the screen falls back
  /// to the last used account, then the first account.
  final String? accountId;
  final String note;
  final bool saving;

  Satang? get amount {
    final a = Satang.tryParse(amountText);
    return a != null && a.value > 0 ? a : null;
  }

  bool canSave({required String? resolvedAccountId}) =>
      !saving &&
      amount != null &&
      categoryId != null &&
      resolvedAccountId != null;

  AddTransactionState copyWith({
    EntryKind? kind,
    DateTime? date,
    String? amountText,
    String? Function()? categoryId,
    String? accountId,
    String? note,
    bool? saving,
  }) => AddTransactionState(
    kind: kind ?? this.kind,
    date: date ?? this.date,
    amountText: amountText ?? this.amountText,
    categoryId: categoryId != null ? categoryId() : this.categoryId,
    accountId: accountId ?? this.accountId,
    note: note ?? this.note,
    saving: saving ?? this.saving,
  );
}

/// Satang → the text the amount field accepts: 35000 → "350", 35050 → "350.50".
String amountTextOf(int satang) {
  final baht = satang ~/ 100;
  final rest = satang % 100;
  return rest == 0 ? '$baht' : '$baht.${rest.toString().padLeft(2, '0')}';
}

/// Form state for a new transaction ([editId] null) or an existing one.
class AddTransactionController extends AsyncNotifier<AddTransactionState> {
  AddTransactionController(this.editId);

  final String? editId;

  bool get isEdit => editId != null;

  TransactionRepository get _repo => ref.read(transactionRepositoryProvider);

  @override
  FutureOr<AddTransactionState> build() {
    final id = editId;
    if (id == null) {
      // Synchronous so the add form shows without a loading frame.
      return AddTransactionState(
        kind: EntryKind.expense,
        date: ref.read(clockProvider)(),
      );
    }
    return _load(id);
  }

  Future<AddTransactionState> _load(String id) async {
    final tx = await _repo.getById(id);
    if (tx == null) throw StateError('ไม่พบรายการ');
    return AddTransactionState(
      kind: tx.kind,
      date: tx.occurredOn,
      amountText: amountTextOf(tx.amount),
      categoryId: tx.categoryId,
      accountId: tx.accountId,
      note: tx.note,
    );
  }

  void _set(AddTransactionState Function(AddTransactionState) f) {
    final s = state.value;
    if (s != null) state = AsyncData(f(s));
  }

  void setKind(EntryKind kind) => _set(
    (s) => kind == s.kind
        ? s
        // Categories are per kind, so the old pick no longer applies.
        : s.copyWith(kind: kind, categoryId: () => null),
  );

  void setAmountText(String text) => _set((s) => s.copyWith(amountText: text));
  void selectCategory(String id) =>
      _set((s) => s.copyWith(categoryId: () => id));
  void selectAccount(String id) => _set((s) => s.copyWith(accountId: id));
  void setDate(DateTime date) => _set((s) => s.copyWith(date: date));
  void setNote(String note) => _set((s) => s.copyWith(note: note));

  /// Adds or updates. Returns true when saved.
  Future<bool> save({required String? resolvedAccountId}) async {
    final s = state.value;
    if (s == null || !s.canSave(resolvedAccountId: resolvedAccountId)) {
      return false;
    }
    _set((s) => s.copyWith(saving: true));
    try {
      final tx = NewTransaction(
        kind: s.kind,
        amount: s.amount!,
        accountId: resolvedAccountId!,
        categoryId: s.categoryId!,
        occurredOn: s.date,
        note: s.note,
      );
      final id = editId;
      if (id == null) {
        await _repo.add(tx);
      } else {
        await _repo.update(id, tx);
      }
      return true;
    } finally {
      if (ref.mounted) _set((s) => s.copyWith(saving: false));
    }
  }

  /// Soft-deletes the edited transaction.
  Future<void> delete() async {
    final id = editId;
    if (id != null) await _repo.delete(id);
  }
}

final addTransactionControllerProvider = AsyncNotifierProvider.autoDispose
    .family<AddTransactionController, AddTransactionState, String?>(
      AddTransactionController.new,
    );
