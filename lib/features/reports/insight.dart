import '../../core/money.dart';
import '../transactions/transaction_repository.dart';
import 'report_period.dart';
import 'report_repository.dart';
import '../../l10n/strings.dart';

/// One-line summary under the report, e.g.
/// "เดือนนี้ใช้จ่ายน้อยกว่าเดือนก่อน 6% — หมวดอาหารสูงสุด".
/// Null when there is no spending to talk about.
String? buildInsight({
  required ReportPeriod period,
  required bool isCurrent,
  required CycleTotals current,
  required CycleTotals? previous,
  required CategorySpend? top,
}) {
  if (current.expense.value == 0) return null;

  final prev = previous?.expense.value ?? 0;
  final pct = prev == 0
      ? null
      : ((current.expense.value - prev) / prev * 100).round();
  return tr.isEn
      ? _english(period, isCurrent, current, pct, top)
      : _thai(period, isCurrent, current, pct, top);
}

String _thai(
  ReportPeriod period,
  bool isCurrent,
  CycleTotals current,
  int? pct,
  CategorySpend? top,
) {
  final unit = period.unit;
  final subject = isCurrent ? '$unitนี้' : 'ช่วง ${period.label} ';
  final compare = switch (pct) {
    null => '$subjectใช้จ่ายไป ${formatThb(current.expense, compact: true)}',
    0 => '$subjectใช้จ่ายใกล้เคียงกับ$unitก่อน',
    < 0 => '$subjectใช้จ่ายน้อยกว่า$unitก่อน ${-pct}%',
    _ => '$subjectใช้จ่ายมากกว่า$unitก่อน $pct%',
  };
  return top == null ? compare : '$compare — หมวด${top.name}สูงสุด';
}

String _english(
  ReportPeriod period,
  bool isCurrent,
  CycleTotals current,
  int? pct,
  CategorySpend? top,
) {
  final unit = switch (period.kind) {
    ReportKind.week => 'week',
    ReportKind.month => 'month',
    ReportKind.year => 'year',
  };
  final subject = isCurrent ? 'This $unit' : 'In ${period.label}';
  final compare = switch (pct) {
    null => '$subject you spent ${formatThb(current.expense, compact: true)}',
    0 => '$subject you spent about the same as last $unit',
    < 0 => '$subject you spent ${-pct}% less than last $unit',
    _ => '$subject you spent $pct% more than last $unit',
  };
  return top == null ? compare : '$compare — ${top.name} was highest';
}
