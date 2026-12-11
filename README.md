# Zen Salon booking app (Flutter + Firebase)

Customers book **hair**, **makeup** and **nails** appointments, reschedule them and cancel them.
Double bookings are impossible: each category has one station, and two bookings can never share a time slot.

## Run it

```bash
flutter pub add cloud_firestore firebase_auth   # pins versions that match firebase_core
flutter pub get
firebase deploy --only firestore:rules --project zen-masumpa-salon
flutter run -d chrome        # or an emulator / simulator
```

### One-time setup in the Firebase console

1. **Firestore Database > Create database** (the rules are in `firestore.rules`).
2. **Authentication > Sign-in method**: enable **Anonymous** (customers) and **Email/Password** (the owner). Leave "Email link" off.
3. **Make the owner account**
   1. Authentication > **Users** > **Add user**: the owner's email and a password.
   2. Copy that user's **User UID**.
   3. Firestore Database > **Start collection** `admins` > **Document ID** = the UID, add any field (for example `role` = `owner`) > Save.

Anyone with a document in `admins` is the owner. The app can never write to that collection.

Tests (no Firebase needed): `flutter test`

## The two sides of the app

**Customers** tap *Book an appointment* (no password). They pick a service, a day and a time, and send a
request. It shows as *Awaiting confirmation* until the owner confirms. They can reschedule or cancel their own
bookings under *My bookings*.

**Salon owner** taps *Salon owner login*. The dashboard shows every customer's appointment with name, phone,
service and time, filtered by *To confirm*, *Upcoming* and *History* and by hair, makeup or nails. The owner can
**Confirm**, **Reschedule** (live free slots, same double-booking checks) and **Cancel**.

A booking holds its time from the moment it is requested, so two people can never get the same slot, even
while one is still waiting for confirmation.

## How it works

| Piece | File |
| --- | --- |
| Salon hours, 30-minute grid, Johannesburg time | `lib/core/salon_time.dart` |
| Validation: past, hours, grid, name/phone | `lib/logic/booking_rules.dart` |
| Free-slot calculation for a day | `lib/logic/slot_calculator.dart` |
| Create / confirm / reschedule / cancel / list (the "endpoints") | `lib/data/booking_repository.dart` |
| Menu (Firestore `services`, or built-in defaults) | `lib/data/service_repository.dart`, `default_services.dart` |
| Server-side security and double-booking guard | `firestore.rules` |

### Data model

```
services/{id}        name, category (hair|makeup|nails), durationMinutes, priceZar, active
bookings/{id}        userId, serviceId, serviceName, category, durationMinutes,
                     customerName, customerPhone, start, end, status (pending|confirmed|cancelled),
                     createdAt, updatedAt, cancelledAt
slots/{category}_{minute}   category, day, startMinute, startAt, bookingId, userId
```

`slots` is the lock. A 60-minute booking at 10:00 creates `hair_<10:00>` and `hair_<10:30>`.
A second booking that overlaps wants one of the same documents, so its transaction fails with
"that time has just been taken", and the security rules also refuse to overwrite an existing slot.

### Booking flow (the three operations)

| Operation | What it checks | What it writes (one transaction) |
| --- | --- | --- |
| `createBooking` (starts as pending) | name and phone, future time, open day, inside 09:00-17:00, on the half hour, every needed slot free | booking + its slots |
| `rescheduleBooking` | owner, still confirmed, not started, new time valid, only the *new* slots are checked (own slots do not clash) | new times on the booking, release old slots, claim new ones |
| `confirmBooking` (owner only) | still pending and in the future | status = confirmed |
| `cancelBooking` | owner, still confirmed, not started | status = cancelled, release slots |

Errors are typed (`SlotUnavailableException`, `PastBookingException`, `OutsideHoursException`,
`InvalidBookingException`, ...) and each has a message that is safe to show.

### Assumptions to change if needed

- Open Monday to Saturday, 09:00 to 17:00 (`SalonTime.openHour`, `closeHour`, `isOpenDay`).
- One station per category (so at most one hair, one makeup and one nails booking at any time).
- Placeholder prices and durations in `default_services.dart`. To manage them in Firebase instead, add
  documents to `services` with `active: true`; they replace the defaults.
- Customers see only their own bookings; the owner sees all of them.
