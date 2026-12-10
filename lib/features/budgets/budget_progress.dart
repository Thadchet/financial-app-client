import '../../core/money.dart';
import '../../core/period.dart';

/// ปกติ < 80% · ใกล้เต็ม 80–99% · เกิน ≥ 100% (design "Budget — Feature & Logic").
enum BudgetLevel { ok, near, over }

/// How far a budget is through its cycle. Pure maths, no I/O.
///
/// Days count whole local days and today counts as passed, so on the last
/// day of the cycle [elapsed] is 1 and [daysLeft] is 1 (today).
class BudgetProgress {
  BudgetProgress({
    required this.amount,
    required this.spent,
    required Cycle cycle,
    required DateTime today,
  }) : _start = cycle.start,
       totalDays = cycle.endExclusive.difference(cycle.start).inDays,
       daysLeft = cycle.daysLeft(today).clamp(0, 1 << 30) {
    daysPassed = (totalDays - daysLeft + 1).clamp(1, totalDays);
  }

  static const nearRatio = 0.8;

  /// Ratio by which spending may run ahead of an even pace before the
  /// overview warns about it.
  static const paceSlack = 0.05;

  final Satang amount;
  final Satang spent;
  final DateTime _start;
  final int totalDays;

  /// Days left including today.
  final int daysLeft;

  /// Days passed including today, at least 1.
  late final int daysPassed;

  /// Spent ÷ amount; above 1 when over budget.
  double get ratio => amount.value <= 0 ? 0 : spent.value / amount.value;

  /// Share of the cycle passed, 0–1: where an even pace would be today.
  double get elapsed => daysPassed / totalDays;

  Satang get available => amount - spent;

  BudgetLevel get level => ratio >= 1
      ? BudgetLevel.over
      : ratio >= nearRatio
      ? BudgetLevel.near
      : BudgetLevel.ok;

  /// Spending is clearly ahead of an even pace but not yet over.
  bool get aheadOfPace =>
      level != BudgetLevel.over && ratio > elapsed + paceSlack;

  /// What can still be spent per remaining day, rounded down to whole
  /// baht (0 once nothing is left).
  Satang get dailySafe => available.value <= 0 || daysLeft <= 0
      ? const Satang(0)
      : Satang(available.value ~/ daysLeft ~/ 100 * 100); // whole baht

  /// Even daily share of the whole budget.
  Satang get dailyTarget => Satang(amount.value ~/ totalDays);

  /// Spend at the end of the cycle if the current daily rate continues.
  Satang get forecast => Satang((spent.value / daysPassed * totalDays).round());

  /// Day the budget runs out at the current rate, or null when it won't
  /// within this cycle (or already has).
  DateTime? get runsOutOn {
    if (spent.value <= 0 || level == BudgetLevel.over) return null;
    final perDay = spent.value / daysPassed;
    final day = (amount.value / perDay).ceil(); // 1-based day of the cycle
    if (day > totalDays) return null;
    return DateTime(_start.year, _start.month, _start.day + day - 1);
  }
}
