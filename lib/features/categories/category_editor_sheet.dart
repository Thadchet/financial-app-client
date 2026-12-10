import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../db/database.dart';
import '../../ui/color_picker.dart';
import '../../ui/icons.dart';
import '../../ui/tokens.dart';
import 'category_repository.dart';
import '../../ui/theme.dart';
import '../../l10n/strings.dart';

/// Opens the "หมวดหมู่ใหม่" sheet from design frame 03, or the same sheet
/// prefilled for [existing]. Returns the category id when saved.
Future<String?> showCategoryEditor(
  BuildContext context, {
  required EntryKind kind,
  CategoryRow? existing,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
    ),
    builder: (_) => _CategoryEditor(kind: kind, existing: existing),
  );
}

class _CategoryEditor extends ConsumerStatefulWidget {
  const _CategoryEditor({required this.kind, this.existing});

  final EntryKind kind;
  final CategoryRow? existing;

  @override
  ConsumerState<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends ConsumerState<_CategoryEditor> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late String _icon = widget.existing?.icon ?? categoryIconChoices.first;
  late int _color = widget.existing?.color ?? categoryColorChoices.first;
  String? _error;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  /// Icons in the picker; an icon the category already uses stays first even
  /// if it is not one of the offered choices.
  List<String> get _icons => [
    if (!categoryIconChoices.contains(_icon)) _icon,
    ...categoryIconChoices,
  ];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repo = ref.read(categoryRepositoryProvider);
    setState(() => _saving = true);
    try {
      final err = await repo.validateName(
        widget.kind,
        _name.text,
        exceptId: widget.existing?.id,
      );
      if (err != null) {
        setState(
          () => _error = switch (err) {
            CategoryNameError.empty => tr.enterCategoryName,
            CategoryNameError.tooLong => tr.nameTooLong(maxCategoryName),
            CategoryNameError.duplicate => tr.categoryNameTaken,
          },
        );
        return;
      }
      final String id;
      if (widget.existing case final c?) {
        await repo.update(c.id, name: _name.text, icon: _icon, color: _color);
        id = c.id;
      } else {
        id = await repo.add(
          CategoryDraft(
            kind: widget.kind,
            name: _name.text,
            icon: _icon,
            color: _color,
          ),
        );
      }
      if (mounted) Navigator.of(context).pop(id);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _archive() async {
    final c = widget.existing!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr.deleteCategoryQ(c.name)),
        content: Text(tr.deleteCategoryKeepsTx),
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
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(categoryRepositoryProvider);
    await repo.archive(c.id);
    if (mounted) Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(tr.categoryDeleted(c.name)),
        persist: false,
        action: SnackBarAction(
          label: tr.undo,
          onPressed: () => repo.unarchive(c.id),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = userColor(_color);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isEdit ? tr.editCategory : tr.newCategory,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  widget.kind == EntryKind.expense ? tr.expense : tr.income,
                  style: TextStyle(fontSize: 13, color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('category-name'),
              controller: _name,
              autofocus: !_isEdit,
              maxLength: maxCategoryName,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _save(),
              style: TextStyle(fontSize: 15, color: AppColors.ink),
              decoration: InputDecoration(
                hintText: tr.categoryHint,
                hintStyle: TextStyle(fontSize: 15, color: AppColors.muted),
                counterText: '',
                errorText: _error,
                filled: true,
                fillColor: AppColors.bg,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _icons.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final name = _icons[i];
                  final selected = name == _icon;
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: name,
                    child: GestureDetector(
                      key: Key('icon-$name'),
                      onTap: () => setState(() => _icon = name),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 120),
                        width: 40,
                        decoration: BoxDecoration(
                          color: selected ? softOf(color) : AppColors.bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected ? color : Colors.transparent,
                          ),
                        ),
                        child: Icon(
                          iconFor(name),
                          size: 18,
                          color: selected ? color : AppColors.muted,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final c in categoryColorChoices)
                  Semantics(
                    button: true,
                    selected: c == _color,
                    child: GestureDetector(
                      key: Key('color-${c.toRadixString(16)}'),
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
                  key: const Key('color-custom'),
                  current: _color,
                  isCustom: !categoryColorChoices.contains(_color),
                  onPicked: (c) => setState(() => _color = c),
                ),
              ],
            ),
            const SizedBox(height: 16),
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
                child: Text(_isEdit ? tr.save : tr.createCategory),
              ),
            ),
            if (_isEdit) ...[
              const SizedBox(height: 4),
              TextButton(
                onPressed: _saving ? null : _archive,
                style: TextButton.styleFrom(foregroundColor: AppColors.expense),
                child: Text(tr.deleteCategory),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
