import 'package:flutter/material.dart';

import '../tokens.dart';
import '../../l10n/strings.dart';

/// Cancel / red action dialog for sign-out and delete flows.
Future<bool> confirmDestructive(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(tr.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.expense),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok ?? false;
}
