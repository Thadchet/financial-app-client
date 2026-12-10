import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/period.dart';
import '../../db/database.dart';
import '../../db/providers.dart';
import '../../l10n/strings.dart';

final cycleStartDayProvider = StreamProvider<int>((ref) {
  return ref.watch(databaseProvider).watchKv(KvKeys.cycleStartDay).map((v) {
    final d = int.tryParse(v ?? '') ?? minCycleStartDay;
    return d.clamp(minCycleStartDay, maxCycleStartDay);
  });
});

final displayNameProvider = StreamProvider<String?>((ref) {
  return ref
      .watch(databaseProvider)
      .watchKv(KvKeys.displayName)
      .map((v) => (v == null || v.trim().isEmpty) ? null : v.trim());
});

/// The budget cycle containing today. Null while the setting is loading.
final currentCycleProvider = Provider<Cycle?>((ref) {
  final startDay = ref.watch(cycleStartDayProvider).value;
  if (startDay == null) return null;
  return cycleFor(ref.watch(clockProvider)(), startDay);
});

/// UI language. Thai until the user picks English: many Thai users run
/// their phones in English, so the device language is not a good hint.
final languageProvider = StreamProvider<AppLanguage>((ref) {
  return ref
      .watch(databaseProvider)
      .watchKv(KvKeys.language)
      .map(AppLanguage.fromCode);
});

/// Light, dark, or (until the user picks one) whatever the phone uses.
final themeModeProvider = StreamProvider<ThemeMode>((ref) {
  return ref
      .watch(databaseProvider)
      .watchKv(KvKeys.themeMode)
      .map((v) => ThemeMode.values.asNameMap()[v] ?? ThemeMode.system);
});
