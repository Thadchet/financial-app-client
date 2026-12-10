import '../../core/date_th.dart';
import '../../core/period.dart';

enum ReportKind { week, month, year }

/// One reporting window: a week (Mon–Sun), a budget cycle, or a calendar year.
class ReportPeriod {
  const ReportPeriod(this.kind, this.range, this.cycleStartDay);

  factory ReportPeriod.containing(
    ReportKind kind,
    DateTime date,
    int cycleStartDay,
  ) {
    final d = DateTime(date.year, date.month, date.day);
    final range = switch (kind) {
      ReportKind.week => () {
        final start = DateTime(
          d.year,
          d.month,
          d.day - (d.weekday - DateTime.monday),
        );
        return Cycle(start, DateTime(start.year, start.month, start.day + 7));
      }(),
      ReportKind.month => cycleFor(d, cycleStartDay),
      ReportKind.year => Cycle(DateTime(d.year), DateTime(d.year + 1)),
    };
    return ReportPeriod(kind, range, cycleStartDay);
  }

  final ReportKind kind;
  final Cycle range;
  final int cycleStartDay;

  DateTime get start => range.start;
  DateTime get endExclusive => range.endExclusive;
  DateTime get lastDay => endExclusive.subtract(const Duration(days: 1));

  ReportPeriod get previous => ReportPeriod.containing(
    kind,
    start.subtract(const Duration(days: 1)),
    cycleStartDay,
  );

  /// [count] periods ending with this one, oldest first.
  List<ReportPeriod> trailing(int count) {
    final out = <ReportPeriod>[this];
    while (out.length < count) {
      out.insert(0, out.first.previous);
    }
    return out;
  }

  bool contains(DateTime d) => range.contains(d);

  /// Header / picker label: "ธ.ค. 2569", "25 พ.ย. – 24 ธ.ค.", "1 – 7 ธ.ค.", "2569".
  String get label => switch (kind) {
    ReportKind.month when cycleStartDay == 1 => monthYearShortTh(start),
    ReportKind.year => '${displayYear(start)}',
    _ => _rangeLabel(start, lastDay),
  };

  /// Short label under a trend bar.
  String get shortLabel => switch (kind) {
    ReportKind.week => '${start.day} ${monthShortTh(start)}',
    // A cycle starting late in a month mostly covers the next month
    // (e.g. salary on the 25th → "ธ.ค." for 25 Nov – 24 Dec).
    ReportKind.month => monthShortTh(cycleStartDay <= 15 ? start : lastDay),
    ReportKind.year => '${displayYear(start)}',
  };

  /// "เดือน" / "สัปดาห์" / "ปี" for the Thai insight line.
  String get unit => switch (kind) {
    ReportKind.week => 'สัปดาห์',
    ReportKind.month => 'เดือน',
    ReportKind.year => 'ปี',
  };

  @override
  bool operator ==(Object other) =>
      other is ReportPeriod && other.kind == kind && other.range == range;

  @override
  int get hashCode => Object.hash(kind, range);
}

String _rangeLabel(DateTime a, DateTime b) {
  if (a.month == b.month && a.year == b.year) {
    return '${a.day} – ${b.day} ${monthShortTh(b)}';
  }
  return '${a.day} ${monthShortTh(a)} – ${b.day} ${monthShortTh(b)}';
}
