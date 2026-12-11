import '../core/booking_exceptions.dart';
import '../core/salon_time.dart';
import '../models/service.dart';

/// Pure validation shared by create and reschedule (no Firebase here, so it is
/// easy to unit test).
class BookingRules {
  BookingRules._();

  /// Throws a [BookingException] if a booking of [durationMinutes] cannot
  /// start at [start]. [now] is injected so tests can control the clock.
  static void validateStart({
    required DateTime start,
    required int durationMinutes,
    required DateTime now,
  }) {
    final startUtc = start.toUtc();
    final salon = SalonTime.toSalon(startUtc);

    final onGrid = salon.minute % SalonTime.slotMinutes == 0 &&
        salon.second == 0 &&
        salon.millisecond == 0;
    if (!onGrid) {
      throw const InvalidBookingException(
        'Bookings start on the hour or the half hour.',
      );
    }

    final needed = SalonTime.slotsNeeded(durationMinutes);
    if (needed < 1 || needed > SalonTime.maxSlotsPerBooking) {
      throw const InvalidBookingException(
        'That service length cannot be booked online.',
      );
    }

    if (!startUtc.isAfter(now.toUtc())) {
      throw const PastBookingException();
    }

    final date = SalonTime.salonDateOf(startUtc);
    if (!SalonTime.isOpenDay(date)) {
      throw const OutsideHoursException('The salon is closed on Sundays.');
    }

    final end = startUtc.add(Duration(minutes: needed * SalonTime.slotMinutes));
    if (startUtc.isBefore(SalonTime.opening(date)) ||
        end.isAfter(SalonTime.closing(date))) {
      throw OutsideHoursException(
        'We are open ${SalonTime.openHour.toString().padLeft(2, '0')}:00 to '
        '${SalonTime.closeHour}:00, and the booking must finish by closing '
        'time.',
      );
    }
  }

  static void validateCustomer({
    required String name,
    required String phone,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const InvalidBookingException('Please enter your name.');
    }
    if (trimmedName.length > 80) {
      throw const InvalidBookingException('That name is too long.');
    }
    if (!phoneRegExp.hasMatch(normalizePhone(phone))) {
      throw const InvalidBookingException(
        'Please enter a valid phone number, for example 082 123 4567.',
      );
    }
  }

  static final RegExp phoneRegExp = RegExp(r'^\+?\d{9,15}$');

  /// Strips spaces, dashes and brackets.
  static String normalizePhone(String phone) =>
      phone.replaceAll(RegExp(r'[\s\-()]'), '');
}

/// Deterministic id of one 30-minute slot of one category.
///
/// Because the id is derived from the category and the exact slot start, two
/// bookings that want the same slot want the same document. The database
/// refuses to create that document twice, which is what makes a double
/// booking impossible.
String slotDocId(ServiceCategory category, DateTime slotStart) =>
    '${category.name}_${SalonTime.minuteKey(slotStart)}';

/// The start of every 30-minute slot a booking occupies.
List<DateTime> slotStartsFor(DateTime start, int durationMinutes) {
  final needed = SalonTime.slotsNeeded(durationMinutes);
  final first = start.toUtc();
  return [
    for (var i = 0; i < needed; i++)
      first.add(Duration(minutes: i * SalonTime.slotMinutes)),
  ];
}

/// When the occupied slots end.
DateTime bookingEnd(DateTime start, int durationMinutes) =>
    start.toUtc().add(
          Duration(
            minutes:
                SalonTime.slotsNeeded(durationMinutes) * SalonTime.slotMinutes,
          ),
        );
