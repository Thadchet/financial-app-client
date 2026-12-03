import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/period.dart';
import '../../db/database.dart';
import '../../db/providers.dart';
import '../settings/settings_providers.dart';

const maxCategoryName = 30;

/// Why a name was rejected, or null when it is fine.
enum CategoryNameError { empty, tooLong, duplicate }

class CategoryDraft {
  const CategoryDraft({
    required this.kind,
    required this.name,
    required this.icon,
    required this.color,
  });

  final EntryKind kind;
  final String name;
  final String icon;
  final int color;
}

class CategoryRepository {
  CategoryRepository(this._db);

  final AppDatabase _db;

  /// Active categories of one kind, in user-defined order.
  Stream<List<CategoryRow>> watchByKind(EntryKind kind) {
    final q = _db.select(_db.categories)
      ..where(
        (c) =>
            c.kind.equalsValue(kind) &
            c.deletedAt.isNull() &
            c.archived.equals(false),
      )
      ..orderBy([
        (c) => OrderingTerm.asc(c.sort),
        (c) => OrderingTerm.asc(c.name),
      ]);
    return q.watch();
  }

  /// Number of active categories per kind (for the toggle labels).
  Stream<Map<EntryKind, int>> watchCountsByKind() {
    final c = _db.categories;
    final n = c.id.count();
    final q = _db.selectOnly(c)
      ..addColumns([c.kind, n])
      ..where(c.deletedAt.isNull() & c.archived.equals(false))
      ..groupBy([c.kind]);
    return q.watch().map(
      (rows) => {
        for (final r in rows)
          c.kind.converter.fromSql(r.read(c.kind)!): r.read(n)!,
      },
    );
  }

  /// Transactions per category id inside [range].
  Stream<Map<String, int>> watchUsage(Cycle range) {
    final t = _db.transactions;
    final n = t.id.count();
    final q = _db.selectOnly(t)
      ..addColumns([t.categoryId, n])
      ..where(
        t.deletedAt.isNull() &
            t.occurredOn.isBiggerOrEqualValue(range.start) &
            t.occurredOn.isSmallerThanValue(range.endExclusive),
      )
      ..groupBy([t.categoryId]);
    return q.watch().map(
      (rows) => {for (final r in rows) r.read(t.categoryId)!: r.read(n)!},
    );
  }

  /// Checks a name against the other active categories of the same kind.
  Future<CategoryNameError?> validateName(
    EntryKind kind,
    String name, {
    String? exceptId,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return CategoryNameError.empty;
    if (trimmed.characters.length > maxCategoryName) {
      return CategoryNameError.tooLong;
    }
    final rows =
        await (_db.select(_db.categories)..where(
              (c) =>
                  c.kind.equalsValue(kind) &
                  c.deletedAt.isNull() &
                  c.archived.equals(false),
            ))
            .get();
    final lower = trimmed.toLowerCase();
    final taken = rows.any(
      (c) => c.id != exceptId && c.name.trim().toLowerCase() == lower,
    );
    return taken ? CategoryNameError.duplicate : null;
  }

  /// Appends a new category at the end of its kind. Returns its id.
  Future<String> add(CategoryDraft d) {
    final id = newId();
    return _db.transaction(() async {
      final maxSort = _db.categories.sort.max();
      final last =
          await (_db.selectOnly(_db.categories)
                ..addColumns([maxSort])
                ..where(_db.categories.kind.equalsValue(d.kind)))
              .map((r) => r.read(maxSort))
              .getSingle();
      await _db
          .into(_db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: id,
              kind: d.kind,
              name: d.name.trim(),
              icon: d.icon,
              color: d.color,
              sort: Value((last ?? -1) + 1),
            ),
          );
      await _db.enqueue('categories', id);
      return id;
    });
  }

  /// Name, icon and color only; a category never changes kind because its
  /// transactions would end up on the wrong side.
  Future<void> update(
    String id, {
    required String name,
    required String icon,
    required int color,
  }) => _write(
    id,
    CategoriesCompanion(
      name: Value(name.trim()),
      icon: Value(icon),
      color: Value(color),
    ),
  );

  /// Hides the category from pickers. Its transactions keep it, so reports
  /// and history still show the name.
  Future<void> archive(String id) =>
      _write(id, const CategoriesCompanion(archived: Value(true)));

  Future<void> unarchive(String id) =>
      _write(id, const CategoriesCompanion(archived: Value(false)));

  /// Stores [orderedIds] as the new order (sort = index).
  Future<void> reorder(List<String> orderedIds) => _db.transaction(() async {
    for (final (i, id) in orderedIds.indexed) {
      await _write(id, CategoriesCompanion(sort: Value(i)));
    }
  });

  Future<void> _write(String id, CategoriesCompanion c) =>
      _db.transaction(() async {
        await (_db.update(_db.categories)..where((t) => t.id.equals(id))).write(
          c.copyWith(updatedAt: Value(DateTime.now())),
        );
        await _db.enqueue('categories', id);
      });
}

final categoryRepositoryProvider = Provider(
  (ref) => CategoryRepository(ref.watch(databaseProvider)),
);

final categoriesByKindProvider = StreamProvider.autoDispose
    .family<List<CategoryRow>, EntryKind>(
      (ref, kind) => ref.watch(categoryRepositoryProvider).watchByKind(kind),
    );

final categoryCountsByKindProvider =
    StreamProvider.autoDispose<Map<EntryKind, int>>(
      (ref) => ref.watch(categoryRepositoryProvider).watchCountsByKind(),
    );

/// Transactions per category in the current budget month.
final categoryUsageProvider = StreamProvider.autoDispose<Map<String, int>>((
  ref,
) {
  final cycle = ref.watch(currentCycleProvider);
  if (cycle == null) return const Stream.empty();
  return ref.watch(categoryRepositoryProvider).watchUsage(cycle);
});
