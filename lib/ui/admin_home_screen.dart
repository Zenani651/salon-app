import 'package:flutter/material.dart';

import '../core/booking_exceptions.dart';
import '../core/salon_time.dart';
import '../data/auth_repository.dart';
import '../data/booking_repository.dart';
import '../models/booking.dart';
import '../models/service.dart';
import 'app_theme.dart';
import 'category_style.dart';
import 'reschedule_screen.dart';

enum _View { toConfirm, upcoming, history }

/// The salon owner's dashboard: every customer's appointments, with confirm,
/// reschedule and cancel.
class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({
    super.key,
    required this.auth,
    required this.bookings,
  });

  final AuthRepository auth;
  final BookingRepository bookings;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  late final Stream<List<Booking>> _stream;
  _View _view = _View.toConfirm;
  ServiceCategory? _category;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _stream = widget.bookings.watchAllBookings();
  }

  // ---- actions -------------------------------------------------------------

  Future<void> _run(
    Booking b,
    Future<void> Function() action,
    String okMessage,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy.add(b.id));
    try {
      await action();
      messenger.showSnackBar(SnackBar(content: Text(okMessage)));
    } on BookingException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      debugPrint('Owner action failed: $e');
      messenger.showSnackBar(
        SnackBar(content: Text('Something went wrong: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy.remove(b.id));
    }
  }

  Future<void> _confirm(Booking b) => _run(
        b,
        () => widget.bookings.confirmBooking(b.id),
        'Confirmed ${b.customerName}, ${SalonTime.formatDate(b.start)} '
        'at ${SalonTime.formatTime(b.start)}.',
      );

  Future<void> _cancel(Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this appointment?'),
        content: Text(
          '${b.customerName}\n${b.serviceName}\n'
          '${SalonTime.formatRange(b.start, b.end)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.rose),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cancel appointment'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      b,
      () => widget.bookings.cancelBooking(b.id, asOwner: true),
      'Appointment cancelled. The time is free again.',
    );
  }

  Future<void> _delete(Booking b) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this appointment?'),
        content: Text(
          '${b.customerName}\n${b.serviceName}\n'
          '${SalonTime.formatRange(b.start, b.end)}\n\n'
          'This removes it permanently and frees the time. It cannot be '
          'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Palette.rose),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(
      b,
      () => widget.bookings.deleteBooking(b.id),
      'Appointment deleted.',
    );
  }

  void _reschedule(Booking b) {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => RescheduleScreen(
          booking: b,
          bookings: widget.bookings,
          asOwner: true,
        ),
      ),
    );
  }

  // ---- build ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<Booking>>(
        stream: _stream,
        builder: (context, snapshot) {
          final now = DateTime.now();
          final todayKey = SalonTime.dayKey(now);
          final all = snapshot.data ?? const <Booking>[];

          final toConfirm =
              all.where((b) => b.isPending && b.start.isAfter(now)).toList();
          final upcoming = all.where((b) => b.isUpcoming(now)).toList();
          final today = all
              .where((b) => b.isActive && SalonTime.dayKey(b.start) == todayKey)
              .toList();
          final history = all.where((b) => !b.isUpcoming(now)).toList()
            ..sort((a, b) => b.start.compareTo(a.start));

          var shown = switch (_view) {
            _View.toConfirm => toConfirm,
            _View.upcoming => upcoming,
            _View.history => history,
          };
          if (_category != null) {
            shown = shown.where((b) => b.category == _category).toList();
          }

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              _Header(
                toConfirm: toConfirm.length,
                today: today.length,
                upcoming: upcoming.length,
                onSignOut: widget.auth.signOut,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _viewChip(_View.toConfirm,
                            'To confirm (${toConfirm.length})'),
                        _viewChip(_View.upcoming, 'Upcoming'),
                        _viewChip(_View.history, 'History'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: _category == null,
                          onSelected: (_) => setState(() => _category = null),
                        ),
                        for (final c in ServiceCategory.values)
                          ChoiceChip(
                            avatar: Icon(c.icon, size: 18, color: c.color),
                            label: Text(c.label),
                            selected: _category == c,
                            onSelected: (_) => setState(() => _category = c),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
              if (snapshot.hasError)
                _Message(
                  icon: Icons.error_outline,
                  text: 'Could not load appointments. Check that the '
                      'Firestore rules are deployed and that your account has '
                      'a document in the "admins" collection.',
                  color: Theme.of(context).colorScheme.error,
                )
              else if (!snapshot.hasData)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (shown.isEmpty)
                _Message(
                  icon: _view == _View.toConfirm
                      ? Icons.check_circle_outline
                      : Icons.event_busy_outlined,
                  text: switch (_view) {
                    _View.toConfirm => 'Nothing waiting. You are all caught up!',
                    _View.upcoming => 'No upcoming appointments.',
                    _View.history => 'No past or cancelled appointments.',
                  },
                  color: Palette.plum,
                )
              else
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _grouped(shown, now),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _viewChip(_View view, String label) => ChoiceChip(
        label: Text(label),
        selected: _view == view,
        onSelected: (_) => setState(() => _view = view),
      );

  /// Appointment cards under a heading for each day.
  List<Widget> _grouped(List<Booking> list, DateTime now) {
    final out = <Widget>[];
    String? lastDay;
    for (final b in list) {
      final day = SalonTime.dayKey(b.start);
      if (day != lastDay) {
        lastDay = day;
        out.add(
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Text(
              day == SalonTime.dayKey(now)
                  ? 'Today · ${SalonTime.formatDate(b.start)}'
                  : SalonTime.formatDate(b.start),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Palette.plum,
                  ),
            ),
          ),
        );
      }
      out.add(_card(b, now));
    }
    return out;
  }

  Widget _card(Booking b, DateTime now) {
    final theme = Theme.of(context);
    final working = _busy.contains(b.id);
    final canEdit = b.isUpcoming(now);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: b.category.color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CategoryBadge(
                          category: b.category,
                          icon: b.category.icon,
                        ),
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
                              Text(
                                '${SalonTime.formatTime(b.start)}–'
                                '${SalonTime.formatTime(b.end)}'
                                '  ·  ${SalonTime.formatDate(b.start)}',
                              ),
                            ],
                          ),
                        ),
                        StatusPill(b.status),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.person_outline, size: 18),
                        const SizedBox(width: 6),
                        Flexible(child: Text(b.customerName)),
                        const SizedBox(width: 16),
                        const Icon(Icons.phone_outlined, size: 18),
                        const SizedBox(width: 6),
                        Flexible(
                          child: SelectableText(b.customerPhone),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (working)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: LinearProgressIndicator(),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (canEdit && b.isPending)
                            FilledButton.icon(
                              onPressed: () => _confirm(b),
                              style: FilledButton.styleFrom(
                                backgroundColor: Palette.confirmed,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                              ),
                              icon: const Icon(Icons.check, size: 18),
                              label: const Text('Confirm'),
                            ),
                          if (canEdit)
                            OutlinedButton.icon(
                              onPressed: () => _reschedule(b),
                              icon: const Icon(Icons.event_repeat, size: 18),
                              label: const Text('Reschedule'),
                            ),
                          if (canEdit)
                            TextButton.icon(
                              onPressed: () => _cancel(b),
                              icon: const Icon(Icons.close, size: 18),
                              label: const Text('Cancel'),
                            ),
                          TextButton.icon(
                            onPressed: () => _delete(b),
                            style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.error,
                            ),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Delete'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.toConfirm,
    required this.today,
    required this.upcoming,
    required this.onSignOut,
  });

  final int toConfirm;
  final int today;
  final int upcoming;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 16,
        20,
        24,
      ),
      decoration: const BoxDecoration(
        gradient: Palette.owner,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Salon dashboard',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Zen Salon · owner',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Sign out',
                onPressed: onSignOut,
                icon: const Icon(Icons.logout, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _Stat(
                label: 'To confirm',
                value: toConfirm,
                color: Palette.pending,
                icon: Icons.hourglass_top,
              ),
              const SizedBox(width: 10),
              _Stat(
                label: 'Today',
                value: today,
                color: Palette.makeup,
                icon: Icons.today,
              ),
              const SizedBox(width: 10),
              _Stat(
                label: 'Upcoming',
                value: upcoming,
                color: Palette.nails,
                icon: Icons.event_available,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final int value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 8),
            Text(
              '$value',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Icon(icon, size: 48, color: color),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: color)),
        ],
      ),
    );
  }
}
