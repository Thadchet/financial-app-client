import 'package:financial_wallet/core/money.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('th_TH'));

  group('Satang.tryParse', () {
    test('whole baht', () => expect(Satang.tryParse('350')?.value, 35000));
    test(
      'with commas and decimals',
      () => expect(Satang.tryParse('1,250.5')?.value, 125050),
    );
    test('two decimals', () => expect(Satang.tryParse('0.07')?.value, 7));
    test('rejects junk', () {
      expect(Satang.tryParse(''), isNull);
      expect(Satang.tryParse('abc'), isNull);
      expect(Satang.tryParse('1.234'), isNull);
      expect(Satang.tryParse('-5'), isNull);
    });
  });

  group('format', () {
    test('full', () => expect(formatThb(const Satang(1845000)), '฿18,450.00'));
    test(
      'compact whole',
      () => expect(formatThb(const Satang(4200000), compact: true), '฿42,000'),
    );
    test(
      'compact keeps decimals when needed',
      () => expect(formatThb(const Satang(12050), compact: true), '฿120.50'),
    );
    test('signed expense', () {
      expect(formatSignedThb(const Satang(12000), isExpense: true), '-฿120');
      expect(
        formatSignedThb(const Satang(4200000), isExpense: false),
        '+฿42,000',
      );
    });
  });
}
