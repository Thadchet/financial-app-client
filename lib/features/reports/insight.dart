import '../../core/money.dart';
import '../transactions/transaction_repository.dart';
import 'report_period.dart';
import 'report_repository.dart';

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

  final unit = period.unit;
  final subject = isCurrent ? '$unitนี้' : 'ช่วง ${period.label} ';
  final prev = previous?.expense.value ?? 0;

  final String compare;
  if (prev == 0) {
    compare = '$subjectใช้จ่ายไป ${formatThb(current.expense, compact: true)}';
  } else {
    final pct = ((current.expense.value - prev) / prev * 100).round();
    compare = switch (pct) {
      0 => '$subjectใช้จ่ายใกล้เคียงกับ$unitก่อน',
      < 0 => '$subjectใช้จ่ายน้อยกว่า$unitก่อน ${-pct}%',
      _ => '$subjectใช้จ่ายมากกว่า$unitก่อน $pct%',
    };
  }

  return top == null ? compare : '$compare — หมวด${top.name}สูงสุด';
}
