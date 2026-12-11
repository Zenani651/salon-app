import '../core/salon_time.dart';

class SlotOption {
  const SlotOption(this.start, this.available);

  /// UTC instant the slot starts.
  final DateTime start;
  final bool available;
}

class SlotCalculator {
  SlotCalculator._();

  /// Every possible start time on [salonDate] for a service of
  /// [durationMinutes], each marked available or not.
  ///
  /// [takenMinutes] holds the [SalonTime.minuteKey] of every 30-minute slot
  /// that is already booked. A start is available only if it is in the
  /// future and *all* the slots the service needs are free.
  static List<SlotOption> forDay({
    required DateTime salonDate,
    required int durationMinutes,
    required Set<int> takenMinutes,
    required DateTime now,
  }) {
    if (!SalonTime.isOpenDay(salonDate)) return const [];

    final needed = SalonTime.slotsNeeded(durationMinutes);
    if (needed < 1 || needed > SalonTime.maxSlotsPerBooking) return const [];

    final step = const Duration(minutes: SalonTime.slotMinutes);
    final latestStart = SalonTime.closing(salonDate).subtract(step * needed);
    final nowUtc = now.toUtc();

    final options = <SlotOption>[];
    for (var s = SalonTime.opening(salonDate);
        !s.isAfter(latestStart);
        s = s.add(step)) {
      var available = s.isAfter(nowUtc);
      if (available) {
        for (var i = 0; i < needed; i++) {
          if (takenMinutes.contains(SalonTime.minuteKey(s.add(step * i)))) {
            available = false;
            break;
          }
        }
      }
      options.add(SlotOption(s, available));
    }
    return options;
  }
}
