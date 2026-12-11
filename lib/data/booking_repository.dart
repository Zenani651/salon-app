import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/booking_exceptions.dart';
import '../core/salon_time.dart';
import '../logic/booking_rules.dart';
import '../models/booking.dart';
import '../models/service.dart';

/// Everything the app can do with bookings: the "endpoints" of the salon API.
///
/// Firestore layout
/// ----------------
/// bookings/{bookingId}  the booking itself (who, what, when, status)
/// slots/{category}_{minute}  one document per 30-minute slot that is taken.
///
/// The slot documents are the double-booking lock. Their ids are derived from
/// the category and the slot start, so two bookings that overlap try to create
/// the same document. Every write below happens in a transaction that first
/// checks those documents, and the security rules only allow a slot document
/// to be *created* (never overwritten), so even a buggy or hostile client
/// cannot take a slot twice.
class BookingRepository {
  BookingRepository({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    DateTime Function()? clock,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance,
        _clock = clock ?? DateTime.now;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final DateTime Function() _clock;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection('bookings');
  CollectionReference<Map<String, dynamic>> get _slots =>
      _db.collection('slots');

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw const InvalidBookingException(
        'You are not signed in yet. Please try again in a moment.',
      );
    }
    return user.uid;
  }

  // ---- read: slots and bookings ------------------------------------------

  /// Live set of taken 30-minute slots (as [SalonTime.minuteKey]s) for one
  /// category on one salon day. Pass [excludeBookingId] when rescheduling so
  /// the booking's own slots count as free.
  Stream<Set<int>> watchTakenSlots(
    ServiceCategory category,
    DateTime salonDate, {
    String? excludeBookingId,
  }) {
    return _slots
        .where('category', isEqualTo: category.name)
        .where('day', isEqualTo: SalonTime.dayKeyOfDate(salonDate))
        .snapshots()
        .map((snap) {
      final taken = <int>{};
      for (final doc in snap.docs) {
        final data = doc.data();
        if (excludeBookingId != null && data['bookingId'] == excludeBookingId) {
          continue;
        }
        taken.add((data['startMinute'] as num).toInt());
      }
      return taken;
    });
  }

  /// The signed-in customer's bookings, soonest first.
  Stream<List<Booking>> watchMyBookings() {
    return _bookings
        .where('userId', isEqualTo: _uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(Booking.fromDoc).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      return list;
    });
  }

  // ---- create ------------------------------------------------------------

  /// Books [service] starting at [start] (a UTC instant on the 30-minute
  /// grid). Throws a [BookingException] with a clear message if the time is in
  /// the past, outside opening hours, or already taken.
  Future<Booking> createBooking({
    required SalonService service,
    required DateTime start,
    required String customerName,
    required String customerPhone,
  }) async {
    final uid = _uid;
    BookingRules.validateCustomer(name: customerName, phone: customerPhone);
    BookingRules.validateStart(
      start: start,
      durationMinutes: service.durationMinutes,
      now: _clock(),
    );

    final startUtc = start.toUtc();
    final endUtc = bookingEnd(startUtc, service.durationMinutes);
    final slotStarts = slotStartsFor(startUtc, service.durationMinutes);
    final bookingRef = _bookings.doc();
    final name = customerName.trim();
    final phone = BookingRules.normalizePhone(customerPhone);

    try {
      await _db.runTransaction((tx) async {
        // Reads first: every slot this booking needs must still be free.
        for (final slotStart in slotStarts) {
          final slot = await tx.get(
            _slots.doc(slotDocId(service.category, slotStart)),
          );
          if (slot.exists) throw const SlotUnavailableException();
        }

        tx.set(bookingRef, {
          'userId': uid,
          'serviceId': service.id,
          'serviceName': service.name,
          'category': service.category.name,
          'durationMinutes': service.durationMinutes,
          'customerName': name,
          'customerPhone': phone,
          'start': Timestamp.fromDate(startUtc),
          'end': Timestamp.fromDate(endUtc),
          'status': BookingStatus.pending.name,
          'createdAt': FieldValue.serverTimestamp(),
        });
        for (final slotStart in slotStarts) {
          tx.set(
            _slots.doc(slotDocId(service.category, slotStart)),
            _slotData(
              category: service.category,
              slotStart: slotStart,
              bookingId: bookingRef.id,
              uid: uid,
            ),
          );
        }
      });
    } on FirebaseException catch (e) {
      throw _translate(e);
    }

    return Booking(
      id: bookingRef.id,
      userId: uid,
      serviceId: service.id,
      serviceName: service.name,
      category: service.category,
      durationMinutes: service.durationMinutes,
      customerName: name,
      customerPhone: phone,
      start: startUtc,
      end: endUtc,
      status: BookingStatus.pending,
    );
  }

  // ---- reschedule --------------------------------------------------------

  /// Moves [bookingId] to [newStart], keeping the same service. The new slots
  /// are checked for double booking (the booking's own current slots do not
  /// count as a clash) and the old slots are released, all in one transaction.
  ///
  /// The salon owner passes [asOwner] to move any customer's booking.
  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime newStart,
    bool asOwner = false,
  }) async {
    final uid = _uid;
    final now = _clock();
    final newStartUtc = newStart.toUtc();
    final bookingRef = _bookings.doc(bookingId);

    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(bookingRef);
        final booking = _loadEditable(snap, uid, asOwner);

        if (!booking.start.isAfter(now.toUtc())) {
          throw const PastBookingException(
            'That booking has already started, so it cannot be moved.',
          );
        }
        BookingRules.validateStart(
          start: newStartUtc,
          durationMinutes: booking.durationMinutes,
          now: now,
        );
        if (newStartUtc == booking.start) {
          throw const InvalidBookingException(
            'That is already your booking time. Pick a different slot.',
          );
        }

        final oldStarts = {
          for (final s in slotStartsFor(booking.start, booking.durationMinutes))
            slotDocId(booking.category, s): s,
        };
        final newStarts = {
          for (final s in slotStartsFor(newStartUtc, booking.durationMinutes))
            slotDocId(booking.category, s): s,
        };

        // Only slots that are new to this booking can clash with someone else.
        final toCreate = newStarts.keys
            .where((id) => !oldStarts.containsKey(id))
            .toList();
        final toRelease = oldStarts.keys
            .where((id) => !newStarts.containsKey(id))
            .toList();

        for (final id in toCreate) {
          final slot = await tx.get(_slots.doc(id));
          if (slot.exists) throw const SlotUnavailableException();
        }

        tx.update(bookingRef, {
          'start': Timestamp.fromDate(newStartUtc),
          'end': Timestamp.fromDate(
            bookingEnd(newStartUtc, booking.durationMinutes),
          ),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        for (final id in toRelease) {
          tx.delete(_slots.doc(id));
        }
        for (final id in toCreate) {
          tx.set(
            _slots.doc(id),
            _slotData(
              category: booking.category,
              slotStart: newStarts[id]!,
              bookingId: booking.id,
              uid: booking.userId, // the slots stay the customer's
            ),
          );
        }
      });
    } on FirebaseException catch (e) {
      throw _translate(e);
    }
  }

  // ---- cancel ------------------------------------------------------------

  /// Cancels [bookingId] and frees its slots so someone else can book them.
  /// The salon owner passes [asOwner] to cancel any customer's booking.
  Future<void> cancelBooking(String bookingId, {bool asOwner = false}) async {
    final uid = _uid;
    final now = _clock();
    final bookingRef = _bookings.doc(bookingId);

    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(bookingRef);
        final booking = _loadEditable(snap, uid, asOwner);

        if (!booking.start.isAfter(now.toUtc())) {
          throw const PastBookingException(
            'That booking has already started, so it cannot be cancelled.',
          );
        }

        tx.update(bookingRef, {
          'status': BookingStatus.cancelled.name,
          'cancelledAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        for (final s
            in slotStartsFor(booking.start, booking.durationMinutes)) {
          tx.delete(_slots.doc(slotDocId(booking.category, s)));
        }
      });
    } on FirebaseException catch (e) {
      throw _translate(e);
    }
  }

  // ---- owner: confirm and list everything --------------------------------

  /// Owner only (the security rules refuse anyone else): marks a pending
  /// booking as confirmed. The slots were already held since the request.
  Future<void> confirmBooking(String bookingId) async {
    final now = _clock();
    final bookingRef = _bookings.doc(bookingId);

    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(bookingRef);
        if (!snap.exists) throw const BookingNotFoundException();
        final booking = Booking.fromDoc(snap);
        if (!booking.isActive) throw const BookingNotActiveException();
        if (booking.isConfirmed) return; // already done
        if (!booking.start.isAfter(now.toUtc())) {
          throw const PastBookingException(
            'That appointment time has passed, so it cannot be confirmed.',
          );
        }
        tx.update(bookingRef, {
          'status': BookingStatus.confirmed.name,
          'confirmedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw const OwnerOnlyException();
      throw _translate(e);
    }
  }

  /// Owner only: permanently removes a booking and frees any slots it still
  /// holds (so the time can be booked again). Works for past, pending,
  /// confirmed and cancelled bookings.
  Future<void> deleteBooking(String bookingId) async {
    final bookingRef = _bookings.doc(bookingId);
    try {
      await _db.runTransaction((tx) async {
        final snap = await tx.get(bookingRef);
        if (!snap.exists) throw const BookingNotFoundException();
        final booking = Booking.fromDoc(snap);
        if (booking.isActive) {
          for (final s
              in slotStartsFor(booking.start, booking.durationMinutes)) {
            tx.delete(_slots.doc(slotDocId(booking.category, s)));
          }
        }
        tx.delete(bookingRef);
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw const OwnerOnlyException();
      throw _translate(e);
    }
  }

  /// Owner only: every customer's bookings, soonest first.
  Stream<List<Booking>> watchAllBookings() {
    return _bookings.snapshots().map((snap) {
      final list = snap.docs.map(Booking.fromDoc).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      return list;
    });
  }

  // ---- helpers -----------------------------------------------------------

  /// Parses [snap], checking it exists, is not cancelled and (unless the
  /// owner is acting) belongs to [uid].
  Booking _loadEditable(
    DocumentSnapshot<Map<String, dynamic>> snap,
    String uid,
    bool asOwner,
  ) {
    if (!snap.exists) throw const BookingNotFoundException();
    final booking = Booking.fromDoc(snap);
    if (!asOwner && booking.userId != uid) {
      throw const NotYourBookingException();
    }
    if (!booking.isActive) throw const BookingNotActiveException();
    return booking;
  }

  Map<String, dynamic> _slotData({
    required ServiceCategory category,
    required DateTime slotStart,
    required String bookingId,
    required String uid,
  }) =>
      {
        'category': category.name,
        'day': SalonTime.dayKey(slotStart),
        'startMinute': SalonTime.minuteKey(slotStart),
        'startAt': Timestamp.fromDate(slotStart.toUtc()),
        'bookingId': bookingId,
        'userId': uid,
      };

  BookingException _translate(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        // The security rules refuse overwriting a taken slot, so a lost race
        // for a slot surfaces here. (If the rules were never deployed, every
        // write ends up here too, hence the wording.)
        return const InvalidBookingException(
          'We could not save that. The time may have just been taken, so '
          'please pick another slot.',
        );
      case 'unavailable':
      case 'deadline-exceeded':
        return const InvalidBookingException(
          'No connection. Check your internet and try again.',
        );
      default:
        return InvalidBookingException(
          'Something went wrong (${e.code}). Please try again.',
        );
    }
  }
}
