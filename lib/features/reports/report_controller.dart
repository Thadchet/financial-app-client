import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/period.dart';
import '../settings/settings_providers.dart';
import 'report_period.dart';

class ReportSelection {
  const ReportSelection(this.kind, this.anchor);

  final ReportKind kind;

  /// Any date inside the selected period.
  final DateTime anchor;
}

class ReportController extends Notifier<ReportSelection> {
  @override
  ReportSelection build() =>
      ReportSelection(ReportKind.month, ref.read(clockProvider)());

  /// Switching granularity jumps back to the period containing today.
  void setKind(ReportKind kind) {
    if (kind != state.kind) {
      state = ReportSelection(kind, ref.read(clockProvider)());
    }
  }

  void select(ReportPeriod p) => state = ReportSelection(p.kind, p.start);
}

final reportControllerProvider =
    NotifierProvider<ReportController, ReportSelection>(ReportController.new);

final selectedReportPeriodProvider = Provider<ReportPeriod>((ref) {
  final sel = ref.watch(reportControllerProvider);
  final startDay = ref.watch(cycleStartDayProvider).value ?? minCycleStartDay;
  return ReportPeriod.containing(sel.kind, sel.anchor, startDay);
});

/// Whether [p] is the period containing today.
final isCurrentPeriodProvider = Provider.family<bool, ReportPeriod>(
  (ref, p) => p.contains(ref.watch(clockProvider)()),
);
