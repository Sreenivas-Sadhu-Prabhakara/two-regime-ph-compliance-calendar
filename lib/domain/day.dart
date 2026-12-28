/// Calendar days with no clock and no time zone.
///
/// A due date is a day on the wall calendar, so the domain works in [Day]s and
/// never in instants. "Today" is always passed in by the caller, taken at the
/// moment it is needed.
library;

const List<String> monthNames = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

const List<String> _weekdayNames = <String>[
  'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
];

class Day implements Comparable<Day> {
  /// Out-of-range parts roll over like a calendar: month 13 is January of the
  /// next year, and day 0 is the last day of the month before.
  factory Day(int year, int month, int day) {
    final d = DateTime.utc(year, month, day);
    return Day._(d.year, d.month, d.day);
  }

  const Day._(this.year, this.month, this.day);

  factory Day.fromDateTime(DateTime at) => Day._(at.year, at.month, at.day);

  /// Strict `YYYY-MM-DD`; `null` for anything else, including a day that does
  /// not exist (`2026-02-30`).
  static Day? tryParse(String text) {
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text.trim());
    if (m == null) return null;
    final y = int.parse(m.group(1)!);
    final mo = int.parse(m.group(2)!);
    final d = int.parse(m.group(3)!);
    final day = Day(y, mo, d);
    return day.year == y && day.month == mo && day.day == d ? day : null;
  }

  /// Like [tryParse] but throws, for reading the stored book.
  static Day parse(Object? value) {
    final d = value is String ? tryParse(value) : null;
    if (d == null) throw FormatException('not a YYYY-MM-DD day: $value');
    return d;
  }

  final int year;
  final int month;
  final int day;

  /// Last day of [month] in [year].
  static Day endOfMonth(int year, int month) => Day(year, month + 1, 0);

  DateTime get _utc => DateTime.utc(year, month, day);

  /// 1 = Monday … 7 = Sunday.
  int get weekday => _utc.weekday;
  bool get isWeekend => weekday >= DateTime.saturday;

  Day addDays(int days) => Day(year, month, day + days);

  /// Whole days from this day to [other]; negative when [other] is earlier.
  int daysUntil(Day other) => other._utc.difference(_utc).inDays;

  bool isBefore(Day other) => compareTo(other) < 0;
  bool isAfter(Day other) => compareTo(other) > 0;

  String get iso =>
      '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  /// `15 Mar 2027`.
  String get label => '$day ${monthNames[month - 1]} $year';

  /// `Mon 15 Mar 2027`.
  String get longLabel => '${_weekdayNames[weekday - 1]} $label';

  @override
  int compareTo(Day other) => iso.compareTo(other.iso);

  @override
  bool operator ==(Object other) => other is Day && other.iso == iso;

  @override
  int get hashCode => iso.hashCode;

  @override
  String toString() => iso;
}

Day minDay(Day a, Day b) => a.isBefore(b) ? a : b;
Day maxDay(Day a, Day b) => a.isAfter(b) ? a : b;
