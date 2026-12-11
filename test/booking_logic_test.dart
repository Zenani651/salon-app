import 'package:flutter_application_1/core/booking_exceptions.dart';
import 'package:flutter_application_1/core/salon_time.dart';
import 'package:flutter_application_1/logic/booking_rules.dart';
import 'package:flutter_application_1/logic/slot_calculator.dart';
import 'package:flutter_application_1/models/service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Thursday 10 Dec 2026, 12:00 in Johannesburg (10:00 UTC).
  final now = DateTime.utc(2026, 12, 10, 10);
  final thursday = DateTime.utc(2026, 12, 10);
  final friday = DateTime.utc(2026, 12, 11);
  final sunday = DateTime.utc(2026, 12, 13);

  DateTime at(DateTime day, int hour, [int minute = 0]) =>
      SalonTime.atSalon(day, hour, minute);

  group('SalonTime', () {
    test('converts to Johannesburg time (UTC+2)', () {
      expect(at(friday, 9), DateTime.utc(2026, 12, 11, 7));
      expect(SalonTime.formatTime(at(friday, 9, 30)), '09:30');
      expect(SalonTime.formatDate(at(friday, 9)), 'Fri 11 Dec');
    });

    test('late UTC evening is already the next salon day', () {
      expect(
        SalonTime.salonDateOf(DateTime.utc(2026, 12, 10, 23)),
        friday,
      );
    });

    test('slotsNeeded rounds up to whole 30 minute slots', () {
      expect(SalonTime.slotsNeeded(30), 1);
      expect(SalonTime.slotsNeeded(45), 2);
      expect(SalonTime.slotsNeeded(60), 2);
      expect(SalonTime.slotsNeeded(90), 3);
      expect(SalonTime.slotsNeeded(240), 8);
    });

    test('upcomingOpenDays skips Sundays', () {
      final days = SalonTime.upcomingOpenDays(now, count: 5);
      expect(days, [
        DateTime.utc(2026, 12, 10),
        DateTime.utc(2026, 12, 11),
        DateTime.utc(2026, 12, 12),
        DateTime.utc(2026, 12, 14),
        DateTime.utc(2026, 12, 15),
      ]);
    });
  });

  group('SlotCalculator', () {
    test('empty day offers every 30 minutes from 09:00 to 16:00 for 60 min', () {
      final options = SlotCalculator.forDay(
        salonDate: friday,
        durationMinutes: 60,
        takenMinutes: {},
        now: now,
      );
      expect(options.length, 15);
      expect(options.every((o) => o.available), isTrue);
      expect(options.first.start, at(friday, 9));
      expect(options.last.start, at(friday, 16));
    });

    test('a taken slot blocks every start that would overlap it', () {
      final options = SlotCalculator.forDay(
        salonDate: friday,
        durationMinutes: 60,
        takenMinutes: {SalonTime.minuteKey(at(friday, 10))},
        now: now,
      );
      bool availableAt(int h, int m) =>
          options.firstWhere((o) => o.start == at(friday, h, m)).available;

      expect(availableAt(9, 0), isTrue); // 09:00-10:00 ends as 10:00 starts
      expect(availableAt(9, 30), isFalse); // 09:30-10:30 overlaps 10:00
      expect(availableAt(10, 0), isFalse);
      expect(availableAt(10, 30), isTrue);
    });

    test('past times today are not available', () {
      final options = SlotCalculator.forDay(
        salonDate: thursday,
        durationMinutes: 60,
        takenMinutes: {},
        now: now, // 12:00 salon time
      );
      bool availableAt(int h, int m) =>
          options.firstWhere((o) => o.start == at(thursday, h, m)).available;

      expect(availableAt(11, 30), isFalse);
      expect(availableAt(12, 0), isFalse); // starting right now is too late
      expect(availableAt(12, 30), isTrue);
    });

    test('closed on Sundays', () {
      expect(
        SlotCalculator.forDay(
          salonDate: sunday,
          durationMinutes: 60,
          takenMinutes: {},
          now: now,
        ),
        isEmpty,
      );
    });

    test('a 4 hour service must start by 13:00', () {
      final options = SlotCalculator.forDay(
        salonDate: friday,
        durationMinutes: 240,
        takenMinutes: {},
        now: now,
      );
      expect(options.last.start, at(friday, 13));
    });
  });

  group('BookingRules.validateStart', () {
    void check(DateTime start, int minutes) => BookingRules.validateStart(
          start: start,
          durationMinutes: minutes,
          now: now,
        );

    test('accepts a normal future booking', () {
      expect(() => check(at(friday, 10), 60), returnsNormally);
      expect(() => check(at(friday, 16), 60), returnsNormally); // ends at close
    });

    test('rejects the past', () {
      expect(
        () => check(at(thursday, 11), 60),
        throwsA(isA<PastBookingException>()),
      );
    });

    test('rejects off-grid start times', () {
      expect(
        () => check(at(friday, 10, 15), 60),
        throwsA(isA<InvalidBookingException>()),
      );
    });

    test('rejects Sundays and times outside opening hours', () {
      expect(
        () => check(at(sunday, 10), 60),
        throwsA(isA<OutsideHoursException>()),
      );
      expect(
        () => check(at(friday, 8, 30), 60),
        throwsA(isA<OutsideHoursException>()),
      );
      expect(
        () => check(at(friday, 16, 30), 60), // would finish 17:30
        throwsA(isA<OutsideHoursException>()),
      );
    });

    test('rejects services that are too long to book online', () {
      expect(
        () => check(at(friday, 9), 300),
        throwsA(isA<InvalidBookingException>()),
      );
    });
  });

  group('BookingRules.validateCustomer', () {
    test('accepts normal South African numbers', () {
      expect(
        () => BookingRules.validateCustomer(
          name: 'Zenani',
          phone: '082 123 4567',
        ),
        returnsNormally,
      );
      expect(
        () => BookingRules.validateCustomer(
          name: 'Zenani',
          phone: '+27 82 123 4567',
        ),
        returnsNormally,
      );
    });

    test('rejects empty names and bad numbers', () {
      expect(
        () => BookingRules.validateCustomer(name: '  ', phone: '0821234567'),
        throwsA(isA<InvalidBookingException>()),
      );
      expect(
        () => BookingRules.validateCustomer(name: 'Zenani', phone: '123'),
        throwsA(isA<InvalidBookingException>()),
      );
    });
  });

  group('double-booking locks', () {
    Set<String> ids(ServiceCategory c, DateTime start, int minutes) => {
          for (final s in slotStartsFor(start, minutes)) slotDocId(c, s),
        };

    test('overlapping bookings in a category share a slot document', () {
      final a = ids(ServiceCategory.hair, at(friday, 10), 60); // 10:00-11:00
      final b = ids(ServiceCategory.hair, at(friday, 10, 30), 60); // 10:30-11:30
      expect(a.intersection(b), {
        slotDocId(ServiceCategory.hair, at(friday, 10, 30)),
      });
    });

    test('back-to-back bookings do not clash', () {
      final a = ids(ServiceCategory.hair, at(friday, 10), 60);
      final b = ids(ServiceCategory.hair, at(friday, 11), 60);
      expect(a.intersection(b), isEmpty);
    });

    test('hair, makeup and nails can run at the same time', () {
      final hair = ids(ServiceCategory.hair, at(friday, 10), 60);
      final makeup = ids(ServiceCategory.makeup, at(friday, 10), 60);
      final nails = ids(ServiceCategory.nails, at(friday, 10), 60);
      expect(hair.intersection(makeup), isEmpty);
      expect(hair.intersection(nails), isEmpty);
      expect(makeup.intersection(nails), isEmpty);
    });

    test('a 45 minute service occupies two slots', () {
      expect(slotStartsFor(at(friday, 10), 45).length, 2);
      expect(bookingEnd(at(friday, 10), 45), at(friday, 11));
    });
  });
}
