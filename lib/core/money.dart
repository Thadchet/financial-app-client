import 'package:intl/intl.dart';

/// Money is always stored as integer minor units (satang for THB).
/// Never use double for stored amounts.
extension type const Satang(int value) {
  factory Satang.fromBaht(num baht) => Satang((baht * 100).round());

  /// Parses user input like "350", "1,250.5". Returns null if invalid.
  static Satang? tryParse(String input) {
    final cleaned = input.replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(cleaned);
    if (match == null) return null;
    final whole = int.parse(match.group(1)!);
    final frac = (match.group(2) ?? '').padRight(2, '0');
    return Satang(whole * 100 + int.parse(frac));
  }

  Satang operator +(Satang other) => Satang(value + other.value);
  Satang operator -(Satang other) => Satang(value - other.value);
  bool get isNegative => value < 0;
}

final _thb2 = NumberFormat.currency(
  locale: 'th_TH',
  symbol: '฿',
  decimalDigits: 2,
);
final _thb0 = NumberFormat.currency(
  locale: 'th_TH',
  symbol: '฿',
  decimalDigits: 0,
);

/// `฿18,450.00` — or `฿42,000` when [compact] and the amount is whole baht.
String formatThb(Satang amount, {bool compact = false}) {
  final baht = amount.value / 100;
  if (compact && amount.value % 100 == 0) return _thb0.format(baht);
  return _thb2.format(baht);
}

/// `-฿120` / `+฿42,000` as shown in transaction rows.
String formatSignedThb(Satang amount, {required bool isExpense}) {
  final sign = isExpense ? '-' : '+';
  return '$sign${formatThb(Satang(amount.value.abs()), compact: true)}';
}
