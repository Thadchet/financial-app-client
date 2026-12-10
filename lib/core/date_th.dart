// Date display helpers. Storage is always Gregorian. In Thai the Buddhist
// Era (พ.ศ. = ค.ศ. + 543) is applied only when formatting; in English
// dates use the Gregorian year and English month names.
import '../l10n/strings.dart';

const _monthsFullTh = [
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
const _monthsShortTh = [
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

const _monthsFullEn = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _monthsShortEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

List<String> get _monthsFull => tr.isEn ? _monthsFullEn : _monthsFullTh;
List<String> get _monthsShort => tr.isEn ? _monthsShortEn : _monthsShortTh;

int buddhistYear(DateTime d) => d.year + 543;

/// The year as shown in the current language: 2569 in Thai, 2026 in English.
int displayYear(DateTime d) => tr.isEn ? d.year : buddhistYear(d);

/// ธันวาคม 2569
String monthYearTh(DateTime d) =>
    '${_monthsFull[d.month - 1]} ${displayYear(d)}';

/// ธ.ค. 2569
String monthYearShortTh(DateTime d) =>
    '${_monthsShort[d.month - 1]} ${displayYear(d)}';

/// ธ.ค.
String monthShortTh(DateTime d) => _monthsShort[d.month - 1];

/// 2 ธ.ค. 2569
String dayMonthYearTh(DateTime d) =>
    '${d.day} ${_monthsShort[d.month - 1]} ${displayYear(d)}';

/// "วันนี้, 2 ธ.ค. 2569", "เมื่อวาน, 1 ธ.ค. 2569" or just "28 พ.ย. 2569".
String relativeDayLabelTh(DateTime d, {required DateTime now}) {
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  final date = dayMonthYearTh(d);
  return switch (diff) {
    0 => '${tr.today}, $date',
    1 => '${tr.yesterday}, $date',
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
  if (diff == 1) return tr.yesterday;
  final date = '${occurredOn.day} ${_monthsShort[occurredOn.month - 1]}';
  return occurredOn.year == now.year
      ? date
      : '$date ${displayYear(occurredOn)}';
}

const _weekdaysShortTh = ['จ.', 'อ.', 'พ.', 'พฤ.', 'ศ.', 'ส.', 'อา.'];
const _weekdaysShortEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
List<String> get _weekdaysShort =>
    tr.isEn ? _weekdaysShortEn : _weekdaysShortTh;

/// Day group header: "วันนี้", "เมื่อวาน", "พ. 1 ธ.ค." (+ year if not this year).
String dayHeaderTh(DateTime d, {required DateTime now}) {
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return tr.today;
  if (diff == 1) return tr.yesterday;
  final base =
      '${_weekdaysShort[d.weekday - 1]} ${d.day} ${_monthsShort[d.month - 1]}';
  return d.year == now.year ? base : '$base ${displayYear(d)}';
}

/// 09:05 น.
String timeTh(DateTime t) {
  final hm =
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  return tr.isEn ? hm : '$hm น.';
}

/// When a device was last used: "ใช้งานอยู่" (last 5 minutes), "วันนี้ 09:05 น.",
/// "เมื่อวาน 21:10 น." or "28 พ.ย. 2569".
String lastSeenTh(DateTime t, {required DateTime now}) {
  if (now.difference(t).inMinutes < 5) return tr.activeNow;
  final diff = DateTime(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime(t.year, t.month, t.day)).inDays;
  return switch (diff) {
    0 => '${tr.today} ${timeTh(t)}',
    1 => '${tr.yesterday} ${timeTh(t)}',
    _ => dayMonthYearTh(t),
  };
}
