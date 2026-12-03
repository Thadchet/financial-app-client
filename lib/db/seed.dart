import 'package:drift/drift.dart';

import 'database.dart';

/// Default categories and accounts created on first launch (guest or new
/// user). Icon names are Lucide icon names used in the design.
const defaultExpenseCategories = [
  ('อาหาร', 'utensils', 0xFFC2410C),
  ('เดินทาง', 'train-front', 0xFF1D4ED8),
  ('ช้อปปิ้ง', 'shopping-bag', 0xFFBE185D),
  ('บิล', 'receipt', 0xFF7C5E10),
  ('บันเทิง', 'clapperboard', 0xFF6D28D9),
  ('สุขภาพ', 'heart-pulse', 0xFFB91C1C),
  ('กาแฟ', 'coffee', 0xFF16725E),
];

const defaultIncomeCategories = [
  ('เงินเดือน', 'wallet', 0xFF16725E),
  ('โบนัส', 'gift', 0xFF0891B2),
  ('รายได้อื่น', 'coins', 0xFF4B5563),
];

Future<void> seedDefaults(AppDatabase db) async {
  await db.batch((b) {
    var i = 0;
    for (final (name, icon, color) in defaultExpenseCategories) {
      b.insert(
        db.categories,
        CategoriesCompanion.insert(
          id: newId(),
          kind: EntryKind.expense,
          name: name,
          icon: icon,
          color: color,
          sort: Value(i++),
        ),
      );
    }
    i = 0;
    for (final (name, icon, color) in defaultIncomeCategories) {
      b.insert(
        db.categories,
        CategoriesCompanion.insert(
          id: newId(),
          kind: EntryKind.income,
          name: name,
          icon: icon,
          color: color,
          sort: Value(i++),
        ),
      );
    }
    b.insert(
      db.accounts,
      AccountsCompanion.insert(
        id: newId(),
        type: AccountType.cash,
        name: 'เงินสด',
        icon: 'banknote',
        color: 0xFF16725E,
      ),
    );
  });
}
