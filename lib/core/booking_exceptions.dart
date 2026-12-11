/// Clear, user-facing errors for the booking flow. Every one carries a message
/// that is safe to show on screen.
abstract class BookingException implements Exception {
  const BookingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The requested slot (or part of it) is already taken: a double booking.
class SlotUnavailableException extends BookingException {
  const SlotUnavailableException()
      : super(
          'Sorry, that time has just been taken. Please pick another slot.',
        );
}

/// The requested start time is not in the future, or the booking being
/// changed has already started.
class PastBookingException extends BookingException {
  const PastBookingException([
    super.message = 'That time has already passed. Please pick a future slot.',
  ]);
}

/// The slot falls outside opening hours or on a closed day.
class OutsideHoursException extends BookingException {
  const OutsideHoursException(super.message);
}

/// Bad input: empty name, bad phone number, off-grid start time...
class InvalidBookingException extends BookingException {
  const InvalidBookingException(super.message);
}

class BookingNotFoundException extends BookingException {
  const BookingNotFoundException()
      : super('We could not find that booking.');
}

/// Trying to change or cancel a booking that belongs to someone else.
class NotYourBookingException extends BookingException {
  const NotYourBookingException()
      : super('You can only change your own bookings.');
}

/// Trying to change a booking that is already cancelled.
class BookingNotActiveException extends BookingException {
  const BookingNotActiveException()
      : super('That booking has already been cancelled.');
}

/// A customer tried an owner-only action.
class OwnerOnlyException extends BookingException {
  const OwnerOnlyException() : super('Only the salon owner can do that.');
}
