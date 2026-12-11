import 'package:flutter/material.dart';

import '../core/booking_exceptions.dart';
import '../core/salon_time.dart';
import '../data/booking_repository.dart';
import '../models/booking.dart';
import 'slot_picker.dart';

/// Move an existing booking to a new free time.
class RescheduleScreen extends StatefulWidget {
  const RescheduleScreen({
    super.key,
    required this.booking,
    required this.bookings,
    this.asOwner = false,
  });

  final Booking booking;
  final BookingRepository bookings;

  /// True when the salon owner is moving a customer's booking.
  final bool asOwner;

  @override
  State<RescheduleScreen> createState() => _RescheduleScreenState();
}

class _RescheduleScreenState extends State<RescheduleScreen> {
  DateTime? _start;
  bool _busy = false;

  Future<void> _move() async {
    final messenger = ScaffoldMessenger.of(context);
    final start = _start;
    if (start == null) return;

    setState(() => _busy = true);
    try {
      await widget.bookings.rescheduleBooking(
        bookingId: widget.booking.id,
        newStart: start,
        asOwner: widget.asOwner,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Moved to ${SalonTime.formatDate(start)} at '
            '${SalonTime.formatTime(start)}',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on BookingException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      setState(() => _busy = false);
    } catch (_) {
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Something went wrong. Please retry.')),
      );
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Reschedule')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(b.serviceName, style: theme.textTheme.titleLarge),
            if (widget.asOwner) ...[
              const SizedBox(height: 4),
              Text('For ${b.customerName} · ${b.customerPhone}'),
            ],
            const SizedBox(height: 4),
            Text(
              'Currently ${SalonTime.formatRange(b.start, b.end)}',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 24),
            SlotPicker(
              repository: widget.bookings,
              category: b.category,
              durationMinutes: b.durationMinutes,
              excludeBookingId: b.id,
              onChanged: (start) => setState(() => _start = start),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: (_busy || _start == null) ? null : _move,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.event_repeat),
              label: Text(
                _start == null
                    ? 'Choose a new time'
                    : 'Move to ${SalonTime.formatDate(_start!)} at '
                        '${SalonTime.formatTime(_start!)}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
