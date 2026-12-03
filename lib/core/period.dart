/// Budget cycle ("รอบเดือน") based on the user's cycle start day.
///
/// A cycle with start day 25 runs 25 Nov → 24 Dec. Start days are limited to
/// 1–28 so every month has the day.
class Cycle {
  const Cycle(this.start, this.endExclusive);

  final DateTime start;
  final DateTime endExclusive;

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(endExclusive);

  int daysLeft(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    return endExclusive.difference(t).inDays;
  }

  Cycle previous(int startDay) =>
      cycleFor(start.subtract(const Duration(days: 1)), startDay);

  @override
  bool operator ==(Object other) =>
      other is Cycle &&
      other.start == start &&
      other.endExclusive == endExclusive;

  @override
  int get hashCode => Object.hash(start, endExclusive);

  @override
  String toString() => 'Cycle($start → $endExclusive)';
}

const minCycleStartDay = 1;
const maxCycleStartDay = 28;

Cycle cycleFor(DateTime date, int startDay) {
  assert(startDay >= minCycleStartDay && startDay <= maxCycleStartDay);
  final d = startDay.clamp(minCycleStartDay, maxCycleStartDay);
  final start = date.day >= d
      ? DateTime(date.year, date.month, d)
      : DateTime(date.year, date.month - 1, d);
  return Cycle(start, DateTime(start.year, start.month + 1, d));
}
