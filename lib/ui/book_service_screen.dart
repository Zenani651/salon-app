import 'package:flutter/material.dart';

import '../core/booking_exceptions.dart';
import '../core/salon_time.dart';
import '../data/auth_repository.dart';
import '../data/booking_repository.dart';
import '../logic/booking_rules.dart';
import '../models/service.dart';
import 'app_theme.dart';
import 'category_style.dart';
import 'slot_picker.dart';

/// Pick a time for one service, enter contact details, confirm.
class BookServiceScreen extends StatefulWidget {
  const BookServiceScreen({
    super.key,
    required this.service,
    required this.bookings,
  });

  final SalonService service;
  final BookingRepository bookings;

  @override
  State<BookServiceScreen> createState() => _BookServiceScreenState();
}

class _BookServiceScreenState extends State<BookServiceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  DateTime? _start;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill name and phone for customers who have an account.
    AuthRepository().loadProfile().then((p) {
      if (!mounted) return;
      if (_name.text.isEmpty) _name.text = p.name;
      if (_phone.text.isEmpty) _phone.text = p.phone;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_start == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Please choose a day and a time.')),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      final booking = await widget.bookings.createBooking(
        service: widget.service,
        start: _start!,
        customerName: _name.text,
        customerPhone: _phone.text,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Requested: ${booking.serviceName}, '
            '${SalonTime.formatRange(booking.start, booking.end)}. '
            'The salon will confirm shortly.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on BookingException catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      setState(() => _busy = false);
    } catch (e, st) {
      // Show and log the real cause so it can be fixed.
      debugPrint('Booking failed: $e\n$st');
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Something went wrong: $e')),
      );
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = widget.service;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(service.name)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                CategoryBadge(
                  category: service.category,
                  icon: service.category.icon,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${service.category.label} · '
                    '${formatDuration(service.durationMinutes)} · '
                    '${formatPrice(service.priceZar)}',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SlotPicker(
              repository: widget.bookings,
              category: service.category,
              durationMinutes: service.durationMinutes,
              onChanged: (start) => setState(() => _start = start),
            ),
            const SizedBox(height: 24),
            Text('Your details', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone number',
                      hintText: '082 123 4567',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => BookingRules.phoneRegExp
                            .hasMatch(BookingRules.normalizePhone(v ?? ''))
                        ? null
                        : 'Enter a valid phone number',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _busy ? null : _confirm,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(
                _start == null
                    ? 'Request booking'
                    : 'Request ${SalonTime.formatDate(_start!)} at '
                        '${SalonTime.formatTime(_start!)}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
