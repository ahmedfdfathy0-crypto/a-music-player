/// Immutable local calendar date (year-month-day) supplied by an adapter.
///
/// This avoids timezone/UTC confusion inside the pure policy: the adapter is
/// responsible for providing the correct local date for "today".
class WelcomeLocalDate {
  final int year;
  final int month;
  final int day;

  const WelcomeLocalDate({
    required this.year,
    required this.month,
    required this.day,
  });

  /// Returns null when the components do not form a valid calendar date.
  static WelcomeLocalDate? tryCreate({
    required int year,
    required int month,
    required int day,
  }) {
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > _daysInMonth(year, month)) return null;
    return WelcomeLocalDate(year: year, month: month, day: day);
  }

  bool get isValid => tryCreate(year: year, month: month, day: day) != null;

  bool isSameDay(WelcomeLocalDate other) =>
      year == other.year && month == other.month && day == other.day;

  @override
  bool operator ==(Object other) =>
      other is WelcomeLocalDate && isSameDay(other);

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  static int _daysInMonth(int year, int month) {
    switch (month) {
      case DateTime.january:
      case DateTime.march:
      case DateTime.may:
      case DateTime.july:
      case DateTime.august:
      case DateTime.october:
      case DateTime.december:
        return 31;
      case DateTime.april:
      case DateTime.june:
      case DateTime.september:
      case DateTime.november:
        return 30;
      case DateTime.february:
        return _isLeapYear(year) ? 29 : 28;
      default:
        return 0;
    }
  }

  static bool _isLeapYear(int year) {
    if (year % 4 != 0) return false;
    if (year % 100 != 0) return true;
    return year % 400 == 0;
  }
}
