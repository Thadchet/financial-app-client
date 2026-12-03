import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../db/database.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import 'category_editor_sheet.dart';
import 'category_repository.dart';

/// Design frame: 03 จัดการหมวดหมู่
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key, this.initialKind = EntryKind.expense});

  final EntryKind initialKind;

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  late EntryKind _kind = widget.initialKind;

  /// Order shown right after a drag, until the DB stream catches up.
  List<CategoryRow>? _optimistic;

  Future<void> _reorder(List<CategoryRow> current, int from, int to) async {
    final list = [...current];
    final moved = list.removeAt(from);
    list.insert(to, moved);
    setState(() => _optimistic = list);
    await ref.read(categoryRepositoryProvider).reorder([
      for (final c in list) c.id,
    ]);
    if (mounted) setState(() => _optimistic = null);
  }

  @override
  Widget build(BuildContext context) {
    final categories =
        _optimistic ??
        ref.watch(categoriesByKindProvider(_kind)).value ??
        const <CategoryRow>[];
    final counts = ref.watch(categoryCountsByKindProvider).value ?? const {};
    final usage = ref.watch(categoryUsageProvider).value ?? const {};

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Row(
              children: [
                _CircleButton(
                  icon: LucideIcons.chevronLeft,
                  tooltip: 'กลับ',
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
                const Expanded(
                  child: Text(
                    'หมวดหมู่',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
                _CircleButton(
                  icon: LucideIcons.plus,
                  tooltip: 'เพิ่มหมวดหมู่',
                  onPressed: () => showCategoryEditor(context, kind: _kind),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _KindToggle(
              kind: _kind,
              counts: counts,
              onChanged: (k) => setState(() {
                _kind = k;
                _optimistic = null;
              }),
            ),
            const SizedBox(height: 16),
            if (categories.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Text(
                  'ยังไม่มีหมวดหมู่ — แตะ + เพื่อเพิ่ม',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: AppColors.muted),
                ),
              )
            else
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.list),
                ),
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: categories.length,
                  onReorderItem: (from, to) => _reorder(categories, from, to),
                  proxyDecorator: (child, _, _) => Material(
                    color: AppColors.surface,
                    elevation: 4,
                    borderRadius: BorderRadius.circular(12),
                    child: child,
                  ),
                  itemBuilder: (context, i) {
                    final c = categories[i];
                    return _CategoryRow(
                      key: ValueKey(c.id),
                      index: i,
                      category: c,
                      uses: usage[c.id] ?? 0,
                      onTap: () =>
                          showCategoryEditor(context, kind: _kind, existing: c),
                    );
                  },
                ),
              ),
            const SizedBox(height: 12),
            const Text(
              'ลากที่ ⋮⋮ เพื่อเรียงลำดับ ลำดับนี้ใช้ในหน้าเพิ่มรายการ',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.muted),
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

class _KindToggle extends StatelessWidget {
  const _KindToggle({
    required this.kind,
    required this.counts,
    required this.onChanged,
  });

  final EntryKind kind;
  final Map<EntryKind, int> counts;
  final ValueChanged<EntryKind> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(EntryKind k, String label) {
      final selected = k == kind;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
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
                '$label (${counts[k] ?? 0})',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? AppColors.ink : AppColors.muted,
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

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    super.key,
    required this.index,
    required this.category,
    required this.uses,
    required this.onTap,
  });

  final int index;
  final CategoryRow category;
  final int uses;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(category.color);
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
              child: Icon(iconFor(category.icon), size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    uses == 0
                        ? 'ยังไม่มีรายการเดือนนี้'
                        : '$uses รายการเดือนนี้',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: Semantics(
                label: 'ลากเพื่อเรียง ${category.name}',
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
