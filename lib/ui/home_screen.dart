import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../data/booking_repository.dart';
import '../data/service_repository.dart';
import 'my_bookings_tab.dart';
import 'services_tab.dart';

/// The customer side of the app.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.services,
    required this.bookings,
    required this.auth,
  });

  final ServiceRepository services;
  final BookingRepository bookings;
  final AuthRepository auth;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  Future<void> _signOut() async {
    final isGuest = widget.auth.currentUser?.isAnonymous ?? false;
    if (isGuest) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Leave guest session?'),
          content: const Text(
            'Guest bookings are tied to this device. If you leave, they will '
            'no longer show in My bookings (the salon still has them). '
            'Create an account to keep your bookings.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Stay here'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Leave'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await widget.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _tab == 0 ? 'Zen Salon' : 'My bookings',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          ServicesTab(services: widget.services, bookings: widget.bookings),
          MyBookingsTab(bookings: widget.bookings),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.spa_outlined),
            selectedIcon: Icon(Icons.spa),
            label: 'Book',
          ),
          NavigationDestination(
            icon: Icon(Icons.event_note_outlined),
            selectedIcon: Icon(Icons.event_note),
            label: 'My bookings',
          ),
        ],
      ),
    );
  }
}
