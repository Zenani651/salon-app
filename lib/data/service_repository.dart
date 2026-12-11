import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/service.dart';
import 'default_services.dart';

/// Lists the services the salon offers.
class ServiceRepository {
  ServiceRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Services from Firestore, falling back to [defaultServices] when the
  /// collection is empty or cannot be read, so the app always has a menu.
  Stream<List<SalonService>> watchServices() {
    return _db
        .collection('services')
        .where('active', isEqualTo: true)
        .snapshots()
        .map((snap) {
      if (snap.docs.isEmpty) return defaultServices;
      final services = snap.docs.map(SalonService.fromDoc).toList()
        ..sort((a, b) {
          final byCategory = a.category.index.compareTo(b.category.index);
          return byCategory != 0 ? byCategory : a.name.compareTo(b.name);
        });
      return services;
    }).transform(
      StreamTransformer<List<SalonService>, List<SalonService>>.fromHandlers(
        handleError: (error, stackTrace, sink) => sink.add(defaultServices),
      ),
    );
  }
}
