import 'package:flutter/material.dart';

import '../core/salon_time.dart';
import '../data/booking_repository.dart';
import '../logic/slot_calculator.dart';
import '../models/service.dart';

/// Pick a day, then one of its free start times. Availability is live: if
/// someone else books the slot you were looking at, it greys out and your
/// selection is cleared.
class SlotPicker extends StatefulWidget {
  const SlotPicker({
    super.key,
    required this.repository,
    required this.category,
    required this.durationMinutes,
    required this.onChanged,
    this.excludeBookingId,
  });

  final BookingRepository repository;
  final ServiceCategory category;
  final int durationMinutes;

  /// When rescheduling, the booking whose own slots should count as free.
  final String? excludeBookingId;

  /// Called with the chosen start (UTC), or null when nothing is selected.
  final ValueChanged<DateTime?> onChanged;

  @override
  State<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends State<SlotPicker> {
  late final List<DateTime> _days;
  late DateTime _day;
  DateTime? _selected;
  late Stream<Set<int>> _taken;

  @override
  void initState() {
    super.initState();
    _days = SalonTime.upcomingOpenDays(DateTime.now());
    _day = _days.first;
    _taken = _watch();
  }

  Stream<Set<int>> _watch() => widget.repository.watchTakenSlots(
        widget.category,
        _day,
        excludeBookingId: widget.excludeBookingId,
      );

  void _selectDay(DateTime day) {
    setState(() {
      _day = day;
      _selected = null;
      _taken = _watch();
    });
    widget.onChanged(null);
  }

  void _select(DateTime start) {
    setState(() => _selected = start);
    widget.onChanged(start);
  }

  void _clearSelection() {
    if (!mounted || _selected == null) return;
    setState(() => _selected = null);
    widget.onChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Choose a day', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        SizedBox(
          height: 76,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _days.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final day = _days[i];
              final selected = day == _day;
              return ChoiceChip(
                selected: selected,
                onSelected: (_) => _selectDay(day),
                label: SizedBox(
                  width: 44,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(SalonTime.weekdayShort(day)),
                      Text(
                        '${day.day}',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        SalonTime.monthShort(day),
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 20),
        Text('Choose a time', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        StreamBuilder<Set<int>>(
          stream: _taken,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Could not load availability. Check your connection and '
                'that the Firestore rules are deployed.',
                style: TextStyle(color: theme.colorScheme.error),
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final options = SlotCalculator.forDay(
              salonDate: _day,
              durationMinutes: widget.durationMinutes,
              takenMinutes: snapshot.data!,
              now: DateTime.now(),
            );
            final free = options.where((o) => o.available).toList();

            // The slot you picked was taken by someone else: clear it.
            final selected = _selected;
            if (selected != null &&
                !free.any((o) => o.start.isAtSameMomentAs(selected))) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => _clearSelection(),
              );
            }

            if (free.isEmpty) {
              return Text(
                'Fully booked. Try another day.',
                style: theme.textTheme.bodyMedium,
              );
            }

            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in options)
                  ChoiceChip(
                    label: Text(SalonTime.formatTime(o.start)),
                    selected:
                        selected != null && o.start.isAtSameMomentAs(selected),
                    onSelected: o.available ? (_) => _select(o.start) : null,
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
