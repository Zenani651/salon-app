import 'package:cloud_firestore/cloud_firestore.dart';

import 'service.dart';

/// A new request starts as [pending]; the salon owner confirms it.
/// Pending and confirmed bookings both hold their time slots.
enum BookingStatus { pending, confirmed, cancelled }

class Booking {
  const Booking({
    required this.id,
    required this.userId,
    required this.serviceId,
    required this.serviceName,
    required this.category,
    required this.durationMinutes,
    required this.customerName,
    required this.customerPhone,
    required this.start,
    required this.end,
    required this.status,
  });

  final String id;
  final String userId;
  final String serviceId;
  final String serviceName;
  final ServiceCategory category;
  final int durationMinutes;
  final String customerName;
  final String customerPhone;

  /// UTC instants. [end] is the end of the last 30-minute slot the booking
  /// occupies, so it can be a little later than start + durationMinutes.
  final DateTime start;
  final DateTime end;
  final BookingStatus status;

  bool get isConfirmed => status == BookingStatus.confirmed;
  bool get isPending => status == BookingStatus.pending;

  /// Not cancelled: the booking still holds its time slots.
  bool get isActive => status != BookingStatus.cancelled;

  /// Still in the future and not cancelled, so it can be moved or cancelled.
  bool isUpcoming(DateTime now) => isActive && start.isAfter(now);

  factory Booking.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return Booking(
      id: doc.id,
      userId: d['userId'] as String,
      serviceId: d['serviceId'] as String,
      serviceName: d['serviceName'] as String,
      category: ServiceCategory.values.byName(d['category'] as String),
      durationMinutes: (d['durationMinutes'] as num).toInt(),
      customerName: d['customerName'] as String,
      customerPhone: d['customerPhone'] as String,
      start: (d['start'] as Timestamp).toDate().toUtc(),
      end: (d['end'] as Timestamp).toDate().toUtc(),
      status: BookingStatus.values.byName(d['status'] as String),
    );
  }
}
