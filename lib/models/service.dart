import 'package:cloud_firestore/cloud_firestore.dart';

/// The three things the salon offers. Each category has one chair/station:
/// two bookings in the same category can never overlap.
enum ServiceCategory {
  hair('Hair'),
  makeup('Makeup'),
  nails('Nails');

  const ServiceCategory(this.label);

  final String label;
}

class SalonService {
  const SalonService({
    required this.id,
    required this.name,
    required this.category,
    required this.durationMinutes,
    required this.priceZar,
  });

  final String id;
  final String name;
  final ServiceCategory category;
  final int durationMinutes;
  final int priceZar;

  factory SalonService.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return SalonService(
      id: doc.id,
      name: d['name'] as String,
      category: ServiceCategory.values.byName(d['category'] as String),
      durationMinutes: (d['durationMinutes'] as num).toInt(),
      priceZar: (d['priceZar'] as num).toInt(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'category': category.name,
        'durationMinutes': durationMinutes,
        'priceZar': priceZar,
        'active': true,
      };
}
