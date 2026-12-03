/// Thai date display helpers. Storage is always Gregorian; Buddhist Era
/// (พ.ศ. = ค.ศ. + 543) is applied only when formatting.
const _monthsFull = [
  'มกราคม',
  'กุมภาพันธ์',
  'มีนาคม',
  'เมษายน',
  'พฤษภาคม',
  'มิถุนายน',
  'กรกฎาคม',
  'สิงหาคม',
  'กันยายน',
  'ตุลาคม',
  'พฤศจิกายน',
  'ธันวาคม',
];
const _monthsShort = [
  'ม.ค.',
  'ก.พ.',
  'มี.ค.',
  'เม.ย.',
  'พ.ค.',
  'มิ.ย.',
  'ก.ค.',
  'ส.ค.',
  'ก.ย.',
  'ต.ค.',
  'พ.ย.',
  'ธ.ค.',
];

int buddhistYear(DateTime d) => d.year + 543;

/// ธันวาคม 2569
String monthYearTh(DateTime d) =>
    '${_monthsFull[d.month - 1]} ${buddhistYear(d)}';

/// ธ.ค. 2569
String monthYearShortTh(DateTime d) =>
    '${_monthsShort[d.month - 1]} ${buddhistYear(d)}';

/// ธ.ค.
String monthShortTh(DateTime d) => _monthsShort[d.month - 1];

/// 2 ธ.ค. 2569
String dayMonthYearTh(DateTime d) =>
    '${d.day} ${_monthsShort[d.month - 1]} ${buddhistYear(d)}';

/// "วันนี้, 2 ธ.ค. 2569", "เมื่อวาน, 1 ธ.ค. 2569" or just "28 พ.ย. 2569".
String relativeDayLabelTh(DateTime d, {required DateTime now}) {
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  final date = dayMonthYearTh(d);
  return switch (diff) {
    0 => 'วันนี้, $date',
    1 => 'เมื่อวาน, $date',
    _ => date,
  };
}

/// When-label for a transaction row: "12:30" for today (time it was
/// entered), "เมื่อวาน", or "28 พ.ย." for older days.
String transactionWhenTh({
  required DateTime occurredOn,
  required DateTime createdAt,
  required DateTime now,
}) {
  final day = DateTime(occurredOn.year, occurredOn.month, occurredOn.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) {
    final t = createdAt.toLocal();
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }
  if (diff == 1) return 'เมื่อวาน';
  final date = '${occurredOn.day} ${_monthsShort[occurredOn.month - 1]}';
  return occurredOn.year == now.year
      ? date
      : '$date ${buddhistYear(occurredOn)}';
}

const _weekdaysShort = ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'];

/// Day group header: "วันนี้", "เมื่อวาน", "พ. 1 ธ.ค." (+ year if not this year).
String dayHeaderTh(DateTime d, {required DateTime now}) {
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return 'วันนี้';
  if (diff == 1) return 'เมื่อวาน';
  final base =
      '${_weekdaysShort[d.weekday - 1]} ${d.day} ${_monthsShort[d.month - 1]}';
  return d.year == now.year ? base : '$base ${buddhistYear(d)}';
}

/// 09:05 น.
String timeTh(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} น.';

/// When a device was last used: "ใช้งานอยู่" (last 5 minutes), "วันนี้ 09:05 น.",
/// "เมื่อวาน 21:10 น." or "28 พ.ย. 2569".
String lastSeenTh(DateTime t, {required DateTime now}) {
  if (now.difference(t).inMinutes < 5) return 'ใช้งานอยู่';
  final diff = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  return switch (diff) {
    0 => 'วันนี้ ${timeTh(t)}',
    1 => 'เมื่อวาน ${timeTh(t)}',
    _ => dayMonthYearTh(t),
  };
}
