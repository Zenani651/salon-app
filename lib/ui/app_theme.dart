import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/service.dart';

/// The salon's colours: plum and rose, with a colour for each category.
class Palette {
  Palette._();

  static const Color plum = Color(0xFF6A2C70);
  static const Color rose = Color(0xFFE84A5F);
  static const Color blush = Color(0xFFFFF1F4);
  static const Color gold = Color(0xFFF9A826);

  static const Color hair = Color(0xFF7C4DFF); // violet
  static const Color makeup = Color(0xFFEC407A); // pink
  static const Color nails = Color(0xFF00A8A8); // teal

  static const Color pending = Color(0xFFF59E0B); // amber
  static const Color confirmed = Color(0xFF16A34A); // green
  static const Color cancelled = Color(0xFF9CA3AF); // grey

  static const LinearGradient hero = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [plum, rose, gold],
  );

  static const LinearGradient owner = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2B1B3D), plum],
  );
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.plum,
    primary: Palette.plum,
    secondary: Palette.rose,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.blush,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: Palette.plum,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Palette.plum.withValues(alpha: 0.08)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.plum,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      side: BorderSide(color: Palette.plum.withValues(alpha: 0.15)),
      selectedColor: Palette.rose.withValues(alpha: 0.22),
      secondarySelectedColor: Palette.rose.withValues(alpha: 0.22),
      labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      checkmarkColor: Palette.plum,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: Palette.rose.withValues(alpha: 0.18),
    ),
  );
}

extension CategoryColors on ServiceCategory {
  Color get color => switch (this) {
        ServiceCategory.hair => Palette.hair,
        ServiceCategory.makeup => Palette.makeup,
        ServiceCategory.nails => Palette.nails,
      };
}

extension StatusStyle on BookingStatus {
  Color get color => switch (this) {
        BookingStatus.pending => Palette.pending,
        BookingStatus.confirmed => Palette.confirmed,
        BookingStatus.cancelled => Palette.cancelled,
      };

  String get label => switch (this) {
        BookingStatus.pending => 'Awaiting confirmation',
        BookingStatus.confirmed => 'Confirmed',
        BookingStatus.cancelled => 'Cancelled',
      };
}

/// A rounded coloured pill showing a booking's status.
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final c = status.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: c,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Round icon badge in a category's colour.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({
    super.key,
    required this.category,
    required this.icon,
    this.size = 44,
  });

  final ServiceCategory category;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: category.color.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: category.color, size: size * 0.5),
    );
  }
}
