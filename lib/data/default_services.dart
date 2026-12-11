import '../models/service.dart';

/// The salon's menu, used when the Firestore `services` collection is empty.
/// Prices (in rand) and durations are placeholders: edit them here, or add
/// documents to the `services` collection in the Firebase console and those
/// will be used instead.
const List<SalonService> defaultServices = [
  // Hair
  SalonService(
    id: 'hair-blowdry',
    name: 'Wash & blow-dry',
    category: ServiceCategory.hair,
    durationMinutes: 60,
    priceZar: 250,
  ),
  SalonService(
    id: 'hair-cut',
    name: 'Haircut & style',
    category: ServiceCategory.hair,
    durationMinutes: 60,
    priceZar: 350,
  ),
  SalonService(
    id: 'hair-colour',
    name: 'Colour treatment',
    category: ServiceCategory.hair,
    durationMinutes: 120,
    priceZar: 900,
  ),
  SalonService(
    id: 'hair-braids',
    name: 'Braids',
    category: ServiceCategory.hair,
    durationMinutes: 240,
    priceZar: 800,
  ),
  // Makeup
  SalonService(
    id: 'makeup-day',
    name: 'Day makeup',
    category: ServiceCategory.makeup,
    durationMinutes: 60,
    priceZar: 400,
  ),
  SalonService(
    id: 'makeup-event',
    name: 'Event glam',
    category: ServiceCategory.makeup,
    durationMinutes: 90,
    priceZar: 650,
  ),
  SalonService(
    id: 'makeup-bridal',
    name: 'Bridal makeup',
    category: ServiceCategory.makeup,
    durationMinutes: 120,
    priceZar: 1200,
  ),
  // Nails
  SalonService(
    id: 'nails-manicure',
    name: 'Manicure',
    category: ServiceCategory.nails,
    durationMinutes: 45,
    priceZar: 200,
  ),
  SalonService(
    id: 'nails-pedicure',
    name: 'Pedicure',
    category: ServiceCategory.nails,
    durationMinutes: 60,
    priceZar: 250,
  ),
  SalonService(
    id: 'nails-gel',
    name: 'Gel nails',
    category: ServiceCategory.nails,
    durationMinutes: 90,
    priceZar: 380,
  ),
  SalonService(
    id: 'nails-acrylic',
    name: 'Acrylic full set',
    category: ServiceCategory.nails,
    durationMinutes: 120,
    priceZar: 450,
  ),
];
