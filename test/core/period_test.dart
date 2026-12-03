import 'package:financial_wallet/core/date_th.dart';
import 'package:financial_wallet/core/period.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('cycleFor', () {
    test('start day 1 = calendar month', () {
      final c = cycleFor(DateTime(2026, 12, 2), 1);
      expect(c.start, DateTime(2026, 12, 1));
      expect(c.endExclusive, DateTime(2027, 1, 1));
    });

    test('before start day belongs to previous cycle', () {
      final c = cycleFor(DateTime(2026, 12, 2), 25);
      expect(c.start, DateTime(2026, 11, 25));
      expect(c.endExclusive, DateTime(2026, 12, 25));
    });

    test('on start day begins new cycle', () {
      final c = cycleFor(DateTime(2026, 12, 25), 25);
      expect(c.start, DateTime(2026, 12, 25));
      expect(c.endExclusive, DateTime(2027, 1, 25));
    });

    test('January wraps to previous year', () {
      final c = cycleFor(DateTime(2027, 1, 3), 15);
      expect(c.start, DateTime(2026, 12, 15));
    });

    test('contains / daysLeft / previous', () {
      final c = cycleFor(DateTime(2026, 12, 2), 1);
      expect(c.contains(DateTime(2026, 12, 31, 23, 59)), isTrue);
      expect(c.contains(DateTime(2027, 1, 1)), isFalse);
      expect(c.daysLeft(DateTime(2026, 12, 2)), 30);
      expect(c.previous(1).start, DateTime(2026, 11, 1));
    });
  });

  test('transaction when-label', () {
    final now = DateTime(2026, 12, 3, 9);
    String when(DateTime day, [DateTime? created]) => transactionWhenTh(
      occurredOn: day,
      createdAt: created ?? DateTime(2026, 12, 3, 12, 30),
      now: now,
    );
    expect(when(DateTime(2026, 12, 3), DateTime(2026, 12, 3, 8, 5)), '08:05');
    expect(when(DateTime(2026, 12, 2)), 'เมื่อวาน');
    expect(when(DateTime(2026, 11, 28)), '28 พ.ย.');
    expect(when(DateTime(2025, 11, 28)), '28 พ.ย. 2568');
  });

  test('Thai Buddhist-era formatting', () {
    final d = DateTime(2026, 12, 2);
    expect(monthYearTh(d), 'ธันวาคม 2569');
    expect(monthYearShortTh(d), 'ธ.ค. 2569');
    expect(dayMonthYearTh(d), '2 ธ.ค. 2569');
  });
}
