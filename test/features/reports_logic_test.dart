import 'package:financial_wallet/core/money.dart';
import 'package:financial_wallet/features/reports/insight.dart';
import 'package:financial_wallet/features/reports/report_period.dart';
import 'package:financial_wallet/features/reports/report_repository.dart';
import 'package:financial_wallet/features/transactions/transaction_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('th_TH'));
  final today = DateTime(2026, 12, 3); // Thursday

  group('ReportPeriod', () {
    test('week runs Monday to Sunday', () {
      final w = ReportPeriod.containing(ReportKind.week, today, 1);
      expect(w.start, DateTime(2026, 11, 30));
      expect(w.endExclusive, DateTime(2026, 12, 7));
      expect(w.label, '30 พ.ย. – 6 ธ.ค.');
      expect(w.previous.label, '23 – 29 พ.ย.');
    });

    test('month follows the cycle start day', () {
      final m1 = ReportPeriod.containing(ReportKind.month, today, 1);
      expect(m1.label, 'ธ.ค. 2569');
      expect(m1.shortLabel, 'ธ.ค.');

      final m25 = ReportPeriod.containing(ReportKind.month, today, 25);
      expect(m25.start, DateTime(2026, 11, 25));
      expect(m25.label, '25 พ.ย. – 24 ธ.ค.');
      expect(
        m25.shortLabel,
        'ธ.ค.',
        reason: 'late start day → named after next month',
      );
    });

    test('year and trailing', () {
      final y = ReportPeriod.containing(ReportKind.year, today, 1);
      expect(y.label, '2569');
      final six = ReportPeriod.containing(
        ReportKind.month,
        today,
        1,
      ).trailing(6);
      expect(six.map((p) => p.shortLabel), [
        'ก.ค.',
        'ส.ค.',
        'ก.ย.',
        'ต.ค.',
        'พ.ย.',
        'ธ.ค.',
      ]);
    });

    test('equality allows use as provider key', () {
      expect(
        ReportPeriod.containing(ReportKind.month, today, 1),
        ReportPeriod.containing(ReportKind.month, DateTime(2026, 12, 20), 1),
      );
    });
  });

  group('topWithOther', () {
    CategorySpend c(String n, int v) =>
        CategorySpend(name: n, color: 0, total: Satang(v));

    test('keeps up to 5 slices as is', () {
      final five = [c('a', 5), c('b', 4), c('c', 3), c('d', 2), c('e', 1)];
      expect(topWithOther(five).map((s) => s.name), ['a', 'b', 'c', 'd', 'e']);
    });

    test('merges the tail into อื่นๆ', () {
      final six = [
        c('a', 6),
        c('b', 5),
        c('c', 4),
        c('d', 3),
        c('e', 2),
        c('f', 1),
      ];
      final out = topWithOther(six);
      expect(out.map((s) => s.name), ['a', 'b', 'c', 'd', 'อื่นๆ']);
      expect(out.last.total.value, 3);
      expect(out.last.color, otherSliceColor);
    });
  });

  group('buildInsight', () {
    final month = ReportPeriod.containing(ReportKind.month, today, 1);
    CycleTotals spent(int v) =>
        CycleTotals(income: const Satang(0), expense: Satang(v));
    final food = CategorySpend(name: 'อาหาร', color: 0, total: const Satang(1));

    test('no spending → nothing', () {
      expect(
        buildInsight(
          period: month,
          isCurrent: true,
          current: spent(0),
          previous: spent(5),
          top: null,
        ),
        isNull,
      );
    });

    test('less than previous', () {
      expect(
        buildInsight(
          period: month,
          isCurrent: true,
          current: spent(94),
          previous: spent(100),
          top: food,
        ),
        'เดือนนี้ใช้จ่ายน้อยกว่าเดือนก่อน 6% — หมวดอาหารสูงสุด',
      );
    });

    test('more than previous, past period', () {
      expect(
        buildInsight(
          period: month.previous,
          isCurrent: false,
          current: spent(150),
          previous: spent(100),
          top: null,
        ),
        'ช่วง พ.ย. 2569 ใช้จ่ายมากกว่าเดือนก่อน 50%',
      );
    });

    test('no previous spending → absolute amount', () {
      expect(
        buildInsight(
          period: month,
          isCurrent: true,
          current: spent(35000),
          previous: spent(0),
          top: null,
        ),
        'เดือนนี้ใช้จ่ายไป ฿350',
      );
    });
  });
}
