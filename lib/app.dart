import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_application_1/ui/app_theme.dart';

import 'data/auth_repository.dart';
import 'data/booking_repository.dart';
import 'data/service_repository.dart';
import 'ui/admin_home_screen.dart';
import 'ui/home_screen.dart';
import 'ui/welcome_screen.dart';

class ZenSalonApp extends StatelessWidget {
  const ZenSalonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Zen Salon',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const _Root(),
    );
  }
}

/// Chooses the right side of the app from who is signed in:
/// nobody -> welcome, guest or customer account -> customer home,
/// owner account (has an /admins document) -> owner dashboard.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  final _auth = AuthRepository();
  final _services = ServiceRepository();
  final _bookings = BookingRepository();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) return WelcomeScreen(auth: _auth);
        if (user.isAnonymous) return _customerHome();
        // Email accounts: owner if they have an /admins document, otherwise
        // a normal customer. Updates live (no stale role).
        return StreamBuilder<bool>(
          key: ValueKey(user.uid),
          stream: _auth.watchIsOwner(user.uid),
          builder: (context, ownerSnap) {
            if (ownerSnap.data == true) {
              return AdminHomeScreen(auth: _auth, bookings: _bookings);
            }
            return _customerHome();
          },
        );
      },
    );
  }

  Widget _customerHome() =>
      HomeScreen(services: _services, bookings: _bookings, auth: _auth);
}
