import 'package:flutter/material.dart';

import '../core/booking_exceptions.dart';
import '../core/salon_time.dart';
import '../data/booking_repository.dart';
import '../models/booking.dart';
import 'app_theme.dart';
import 'category_style.dart';
import 'reschedule_screen.dart';

/// The customer's bookings, with reschedule and cancel on upcoming ones.
class MyBookingsTab extends StatefulWidget {
  const MyBookingsTab({super.key, required this.bookings});

  final BookingRepository bookings;

  @override
  State<MyBookingsTab> createState() => _MyBookingsTabState();
}

class _MyBookingsTabState extends State<MyBookingsTab> {
  late final Stream<List<Booking>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = widget.bookings.watchMyBookings();
  }

  Future<void> _cancel(Booking b) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: Text(
          '${b.serviceName}\n${SalonTime.formatRange(b.start, b.end)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await widget.bookings.cancelBooking(b.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Booking cancelled.')),
      );
    } on BookingException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Something went wrong. Please retry.')),
      );
    }
  }

  void _reschedule(Booking b) {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => RescheduleScreen(booking: b, bookings: widget.bookings),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StreamBuilder<List<Booking>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Could not load your bookings. Check your connection and '
                'that the Firestore rules are deployed.',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final now = DateTime.now();
        final all = snapshot.data!;
        final upcoming = all.where((b) => b.isUpcoming(now)).toList();
        final history = all.where((b) => !b.isUpcoming(now)).toList()
          ..sort((a, b) => b.start.compareTo(a.start));

        if (all.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No bookings yet. Pick a service on the Book tab and treat '
                'yourself.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (upcoming.isNotEmpty) ...[
              Text('Upcoming', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final b in upcoming) _card(b, upcoming: true),
              const SizedBox(height: 16),
            ],
            if (history.isNotEmpty) ...[
              Text('History', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final b in history) _card(b, upcoming: false),
            ],
          ],
        );
      },
    );
  }

  Widget _card(Booking b, {required bool upcoming}) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CategoryBadge(category: b.category, icon: b.category.icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.serviceName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(SalonTime.formatRange(b.start, b.end)),
                    ],
                  ),
                ),
                StatusPill(b.status),
              ],
            ),
            if (upcoming)
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => _reschedule(b),
                    icon: const Icon(Icons.event_repeat),
                    label: const Text('Reschedule'),
                  ),
                  TextButton.icon(
                    onPressed: () => _cancel(b),
                    icon: const Icon(Icons.close),
                    label: const Text('Cancel'),
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
