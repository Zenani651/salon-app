/// Salon calendar rules and time helpers.
///
/// The salon is in Johannesburg: South African Standard Time, UTC+2, no
/// daylight saving. All instants are stored as UTC; this class converts to
/// "salon wall-clock" time so the same slots show the same times on every
/// device, whatever its timezone.
///
/// A "salon date" is a `DateTime.utc(year, month, day)` holding the calendar
/// day in salon time.
class SalonTime {
  SalonTime._();

  static const Duration utcOffset = Duration(hours: 2);

  /// Bookings are made of whole 30-minute slots.
  static const int slotMinutes = 30;

  static const int openHour = 9;
  static const int closeHour = 17;

  /// Longest booking: 8 slots = 4 hours.
  static const int maxSlotsPerBooking = 8;

  static const List<String> _weekdays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _months = [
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

  /// Salon wall-clock fields for an instant (the result is flagged UTC only so
  /// that Dart does not apply the device timezone on top).
  static DateTime toSalon(DateTime instant) =>
      instant.toUtc().add(utcOffset);

  /// The instant that is [hour]:[minute] on [salonDate] in salon time.
  static DateTime atSalon(DateTime salonDate, int hour, [int minute = 0]) =>
      DateTime.utc(salonDate.year, salonDate.month, salonDate.day, hour, minute)
          .subtract(utcOffset);

  /// The salon calendar day an instant falls on.
  static DateTime salonDateOf(DateTime instant) {
    final s = toSalon(instant);
    return DateTime.utc(s.year, s.month, s.day);
  }

  /// The salon is closed on Sundays.
  static bool isOpenDay(DateTime salonDate) =>
      salonDate.weekday != DateTime.sunday;

  static DateTime opening(DateTime salonDate) => atSalon(salonDate, openHour);

  static DateTime closing(DateTime salonDate) => atSalon(salonDate, closeHour);

  /// How many 30-minute slots a service of [durationMinutes] occupies.
  static int slotsNeeded(int durationMinutes) =>
      (durationMinutes + slotMinutes - 1) ~/ slotMinutes;

  /// Whole minutes since the epoch; the identity of a slot start.
  static int minuteKey(DateTime instant) =>
      instant.toUtc().millisecondsSinceEpoch ~/ 60000;

  /// `yyyy-MM-dd` of the salon day the instant falls on.
  static String dayKey(DateTime instant) => dayKeyOfDate(salonDateOf(instant));

  static String dayKeyOfDate(DateTime salonDate) =>
      '${salonDate.year}-${_two(salonDate.month)}-${_two(salonDate.day)}';

  /// The next [count] days the salon is open, starting from today (salon time).
  static List<DateTime> upcomingOpenDays(DateTime now, {int count = 14}) {
    final days = <DateTime>[];
    var day = salonDateOf(now);
    while (days.length < count) {
      if (isOpenDay(day)) days.add(day);
      day = day.add(const Duration(days: 1));
    }
    return days;
  }

  // ---- formatting -------------------------------------------------------

  static String formatTime(DateTime instant) {
    final s = toSalon(instant);
    return '${_two(s.hour)}:${_two(s.minute)}';
  }

  static String weekdayShort(DateTime salonDate) =>
      _weekdays[salonDate.weekday - 1];

  static String monthShort(DateTime salonDate) =>
      _months[salonDate.month - 1];

  /// e.g. `Fri 11 Dec`
  static String formatDate(DateTime instant) {
    final s = toSalon(instant);
    return '${weekdayShort(s)} ${s.day} ${monthShort(s)}';
  }

  /// e.g. `Fri 11 Dec · 10:00–11:00`
  static String formatRange(DateTime start, DateTime end) =>
      '${formatDate(start)} · ${formatTime(start)}–${formatTime(end)}';

  static String _two(int n) => n.toString().padLeft(2, '0');
}
