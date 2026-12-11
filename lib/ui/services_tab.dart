import 'package:flutter/material.dart';

import '../data/booking_repository.dart';
import '../data/service_repository.dart';
import '../models/service.dart';
import 'app_theme.dart';
import 'book_service_screen.dart';
import 'category_style.dart';

/// The menu: a colourful welcome banner, three category tiles to filter by,
/// and the services with a Book button.
class ServicesTab extends StatefulWidget {
  const ServicesTab({
    super.key,
    required this.services,
    required this.bookings,
  });

  final ServiceRepository services;
  final BookingRepository bookings;

  @override
  State<ServicesTab> createState() => _ServicesTabState();
}

class _ServicesTabState extends State<ServicesTab> {
  late final Stream<List<SalonService>> _stream;
  ServiceCategory? _filter;

  @override
  void initState() {
    super.initState();
    _stream = widget.services.watchServices();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return StreamBuilder<List<SalonService>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final all = snapshot.data!;
        final shown = _filter == null
            ? all
            : all.where((s) => s.category == _filter).toList();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const _Banner(),
            const SizedBox(height: 20),
            Text(
              'What are you booking?',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: Palette.plum,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final c in ServiceCategory.values) ...[
                  Expanded(
                    child: _CategoryTile(
                      category: c,
                      count: all.where((s) => s.category == c).length,
                      selected: _filter == c,
                      onTap: () =>
                          setState(() => _filter = _filter == c ? null : c),
                    ),
                  ),
                  if (c != ServiceCategory.values.last)
                    const SizedBox(width: 10),
                ],
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _filter == null ? 'All services' : '${_filter!.label} services',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (_filter != null)
                  TextButton(
                    onPressed: () => setState(() => _filter = null),
                    child: const Text('Show all'),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (final s in shown) _ServiceCard(
              service: s,
              onBook: () => _book(context, s),
            ),
          ],
        );
      },
    );
  }

  void _book(BuildContext context, SalonService service) {
    Navigator.of(context).push(
      MaterialPageRoute<bool>(
        builder: (_) => BookServiceScreen(
          service: service,
          bookings: widget.bookings,
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: Palette.hero,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Palette.rose.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -6,
            top: -6,
            child: Icon(
              Icons.spa,
              size: 110,
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, gorgeous',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.95),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Treat yourself\nto something lovely',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Open Mon to Sat · 09:00 to 17:00',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final ServiceCategory category;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = category.color;
    final fg = selected ? Colors.white : color;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? color : color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(22),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Icon(category.icon, color: fg, size: 30),
                const SizedBox(height: 8),
                Text(
                  category.label,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '$count services',
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.85),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onBook});

  final SalonService service;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = service.category.color;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onBook,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      CategoryBadge(
                        category: service.category,
                        icon: service.category.icon,
                        size: 48,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              service.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.schedule, size: 15),
                                const SizedBox(width: 4),
                                Text(formatDuration(service.durationMinutes)),
                                const SizedBox(width: 12),
                                Text(
                                  formatPrice(service.priceZar),
                                  style: TextStyle(
                                    color: color,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: onBook,
                        style: FilledButton.styleFrom(
                          backgroundColor: color,
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                        ),
                        child: const Text('Book'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
