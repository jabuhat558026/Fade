import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

enum FavoriteKind { shop, service, barber }

class FadeRepository {
  FadeRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get shops =>
      _firestore.collection('barbershops');

  CollectionReference<Map<String, dynamic>> get services =>
      _firestore.collection('services');

  CollectionReference<Map<String, dynamic>> get barbers =>
      _firestore.collection('barbers');

  CollectionReference<Map<String, dynamic>> get slots =>
      _firestore.collection('barberSlots');

  CollectionReference<Map<String, dynamic>> get bookings =>
      _firestore.collection('bookings');

  CollectionReference<Map<String, dynamic>> get users =>
      _firestore.collection('users');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchShops({
    bool includeInactive = false,
  }) {
    final query = shops;
    if (includeInactive) return query.snapshots();
    return query.where('status', isEqualTo: 'active').snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchServices({
    String? shopId,
    bool includeInactive = false,
  }) {
    Query<Map<String, dynamic>> query = services;
    if (shopId != null) query = query.where('barbershopId', isEqualTo: shopId);
    if (!includeInactive) {
      query = query.where('status', isEqualTo: 'active');
    }
    return query.snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchBarbers({
    String? shopId,
    bool includeInactive = false,
  }) {
    Query<Map<String, dynamic>> query = barbers;
    if (shopId != null) query = query.where('barbershopId', isEqualTo: shopId);
    if (!includeInactive) {
      query = query.where('status', isEqualTo: 'active');
    }
    return query.snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchBookings(AppUser profile) {
    Query<Map<String, dynamic>> query = bookings;
    if (profile.role == AppRole.customer) {
      query = query.where('customerId', isEqualTo: profile.uid);
    } else if (profile.role == AppRole.manager) {
      final shopId = profile.assignedBarbershopId;
      if (shopId == null || shopId.isEmpty) return const Stream.empty();
      query = query.where('barbershopId', isEqualTo: shopId);
    }
    return query.snapshots();
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> watchSlots({
    required String barberId,
    required String date,
  }) {
    return slots
        .where('barberId', isEqualTo: barberId)
        .where('date', isEqualTo: date)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.toList()
            ..sort(
              (left, right) => (left.data()['time'] as String).compareTo(
                right.data()['time'] as String,
              ),
            ),
        );
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchManagers() =>
      users.where('role', isEqualTo: 'manager').snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchCustomers() =>
      users.where('role', isEqualTo: 'customer').snapshots();

  Stream<Set<String>> watchFavorites(String uid, FavoriteKind kind) {
    return users.doc(uid).snapshots().map((snapshot) {
      final values = snapshot.data()?[kind.field];
      return values is List ? values.whereType<String>().toSet() : <String>{};
    });
  }

  Future<void> setFavorite({
    required String uid,
    required FavoriteKind kind,
    required String itemId,
    required bool favorite,
  }) {
    return users.doc(uid).update({
      kind.field: favorite
          ? FieldValue.arrayUnion([itemId])
          : FieldValue.arrayRemove([itemId]),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> createShop(Map<String, dynamic> data, {String? shopId}) async {
    final reference = shopId == null ? shops.doc() : shops.doc(shopId);
    await reference.set({
      ...data,
      'status': 'inactive',
      'managerId': null,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  Future<void> updateShop(String shopId, Map<String, dynamic> data) {
    return shops.doc(shopId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> createService({
    required String shopId,
    required Map<String, dynamic> data,
  }) async {
    final reference = services.doc();
    await reference.set({
      ...data,
      'barbershopId': shopId,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  Future<void> updateService(String serviceId, Map<String, dynamic> data) {
    return services.doc(serviceId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String> createBarber({
    required String shopId,
    required Map<String, dynamic> data,
  }) async {
    final reference = barbers.doc();
    await reference.set({
      ...data,
      'barbershopId': shopId,
      'status': 'active',
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return reference.id;
  }

  Future<void> updateBarber(String barberId, Map<String, dynamic> data) {
    return barbers.doc(barberId).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setActive(
    CollectionReference<Map<String, dynamic>> collection,
    String documentId,
    bool active,
  ) {
    return collection.doc(documentId).update({
      'status': active ? 'active' : 'inactive',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> assignManager({
    required String shopId,
    required String managerUid,
  }) async {
    final shopRef = shops.doc(shopId);
    final userRef = users.doc(managerUid);
    await _firestore.runTransaction((transaction) async {
      final shopSnapshot = await transaction.get(shopRef);
      final userSnapshot = await transaction.get(userRef);
      if (!shopSnapshot.exists || !userSnapshot.exists) {
        throw StateError('The barbershop or user account was not found.');
      }

      final shop = shopSnapshot.data()!;
      final user = userSnapshot.data()!;
      final currentShop = user['assignedBarbershopId'] as String?;
      final currentManager = shop['managerId'] as String?;
      if (user['role'] == 'admin' ||
          (user['role'] != 'customer' && user['role'] != 'manager')) {
        throw StateError('Only a customer account can be assigned as manager.');
      }
      if (currentShop != null && currentShop != shopId) {
        throw StateError('This manager is already assigned to another shop.');
      }
      if (currentManager != null && currentManager != managerUid) {
        throw StateError('This barbershop already has a manager assigned.');
      }
      if (user['status'] == 'inactive') {
        throw StateError('Activate this user account before assigning it.');
      }

      transaction.update(userRef, {
        'role': 'manager',
        'assignedBarbershopId': shopId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(shopRef, {
        'managerId': managerUid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> removeManager(String shopId) async {
    final shopRef = shops.doc(shopId);
    await _firestore.runTransaction((transaction) async {
      final shopSnapshot = await transaction.get(shopRef);
      if (!shopSnapshot.exists) throw StateError('Barbershop was not found.');
      final managerUid = shopSnapshot.data()?['managerId'] as String?;
      if (managerUid == null || managerUid.isEmpty) return;

      final userRef = users.doc(managerUid);
      final userSnapshot = await transaction.get(userRef);
      transaction.update(shopRef, {
        'managerId': null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (userSnapshot.exists) {
        transaction.update(userRef, {
          'role': 'customer',
          'assignedBarbershopId': null,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> updateProfile({
    required String uid,
    required String fullName,
    required String phone,
    required String profileImage,
    required String profileImagePublicId,
  }) {
    return users.doc(uid).update({
      'fullName': fullName.trim(),
      'phone': phone.trim(),
      'profileImage': profileImage,
      'profileImagePublicId': profileImagePublicId,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> createSlots({
    required String shopId,
    required String barberId,
    required DateTime date,
    required TimeOfDayRange range,
    required int intervalMinutes,
  }) async {
    if (![15, 30, 60].contains(intervalMinutes)) {
      throw ArgumentError.value(intervalMinutes, 'intervalMinutes');
    }
    final day = dateKey(date);
    final start = range.start.hour * 60 + range.start.minute;
    final end = range.end.hour * 60 + range.end.minute;
    if (end <= start) throw StateError('End time must be after start time.');

    final references = <DocumentReference<Map<String, dynamic>>>[];
    final times = <String>[];
    for (
      var minute = start;
      minute + intervalMinutes <= end;
      minute += intervalMinutes
    ) {
      final time = timeKey(minute);
      times.add(time);
      references.add(slots.doc(slotId(barberId, day, time)));
    }
    if (references.isEmpty) {
      throw StateError(
        'The selected hours do not contain a complete time slot.',
      );
    }

    await _firestore.runTransaction((transaction) async {
      final existing = <bool>[];
      for (final reference in references) {
        existing.add((await transaction.get(reference)).exists);
      }
      if (existing.any((exists) => exists)) {
        throw StateError('At least one selected time slot already exists.');
      }
      for (var index = 0; index < references.length; index++) {
        transaction.set(references[index], {
          'barberId': barberId,
          'barbershopId': shopId,
          'date': day,
          'time': times[index],
          'appointmentAt': Timestamp.fromDate(
            DateTime(
              date.year,
              date.month,
              date.day,
              int.parse(times[index].substring(0, 2)),
              int.parse(times[index].substring(2, 4)),
            ),
          ),
          'status': 'available',
          'bookingId': null,
          'customerId': null,
          'blockedByBookingId': null,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    });
  }

  Future<void> setSlotBlocked({required String slotId, required bool blocked}) {
    return slots.doc(slotId).update({
      'status': blocked ? 'blocked' : 'available',
      'blockedByBookingId': null,
    });
  }

  Future<void> setDateBlocked({
    required String barberId,
    required String date,
    required bool blocked,
  }) async {
    final snapshot = await slots.where('barberId', isEqualTo: barberId).get();
    final eligible = snapshot.docs.where((document) {
      final data = document.data();
      return data['date'] == date &&
          ((blocked && data['status'] == 'available') ||
              (!blocked && data['status'] == 'blocked'));
    });
    final batch = _firestore.batch();
    for (final document in eligible) {
      batch.update(document.reference, {
        'status': blocked ? 'blocked' : 'available',
        'blockedByBookingId': null,
      });
    }
    await batch.commit();
  }

  Future<String> bookAppointment({
    required AppUser customer,
    required String shopId,
    required String serviceId,
    required String barberId,
    required String slotDocumentId,
    required String paymentMethod,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null || currentUser.uid != customer.uid) {
      throw StateError('Sign in with your customer account to book.');
    }

    final bookingRef = bookings.doc();
    final slotRef = slots.doc(slotDocumentId);
    final shopRef = shops.doc(shopId);
    final serviceRef = services.doc(serviceId);
    final barberRef = barbers.doc(barberId);
    final customerRef = users.doc(customer.uid);

    await _firestore.runTransaction((transaction) async {
      final slotSnapshot = await transaction.get(slotRef);
      final shopSnapshot = await transaction.get(shopRef);
      final serviceSnapshot = await transaction.get(serviceRef);
      final barberSnapshot = await transaction.get(barberRef);
      final customerSnapshot = await transaction.get(customerRef);
      if (!slotSnapshot.exists ||
          !shopSnapshot.exists ||
          !serviceSnapshot.exists ||
          !barberSnapshot.exists ||
          !customerSnapshot.exists) {
        throw StateError('Some appointment details are no longer available.');
      }

      final slot = slotSnapshot.data()!;
      final shop = shopSnapshot.data()!;
      final service = serviceSnapshot.data()!;
      final barber = barberSnapshot.data()!;
      final currentCustomer = customerSnapshot.data()!;
      if (slot['status'] != 'available') {
        throw StateError('That time was just booked. Choose another slot.');
      }
      if ((slot['appointmentAt'] as Timestamp).toDate().isBefore(
        DateTime.now(),
      )) {
        throw StateError('That appointment time has already passed.');
      }
      if (shop['status'] != 'active' ||
          service['status'] != 'active' ||
          barber['status'] != 'active' ||
          service['barbershopId'] != shopId ||
          barber['barbershopId'] != shopId ||
          slot['barbershopId'] != shopId ||
          slot['barberId'] != barberId) {
        throw StateError(
          'The selected shop, service, or barber is unavailable.',
        );
      }

      transaction.update(slotRef, {
        'status': 'booked',
        'bookingId': bookingRef.id,
        'customerId': customer.uid,
      });
      transaction.set(bookingRef, {
        'customerId': customer.uid,
        'customerName': currentCustomer['fullName'] ?? '',
        'barbershopId': shopId,
        'barbershopName': shop['name'] ?? '',
        'serviceId': serviceId,
        'serviceName': service['name'] ?? '',
        'barberId': barberId,
        'barberName': barber['fullName'] ?? '',
        'slotId': slotDocumentId,
        'appointmentDate': slot['date'],
        'appointmentTime': slot['time'],
        'appointmentAt': slot['appointmentAt'],
        'price': service['price'],
        'paymentMethod': paymentMethod,
        'bookingStatus': 'pending',
        'paymentStatus': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
    return bookingRef.id;
  }

  Future<void> cancelBooking(String bookingId) async {
    final bookingRef = bookings.doc(bookingId);
    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);
      if (!bookingSnapshot.exists) throw StateError('Booking was not found.');
      final booking = bookingSnapshot.data()!;
      final status = booking['bookingStatus'];
      if (status != 'pending' && status != 'confirmed') {
        throw StateError('This booking can no longer be cancelled.');
      }

      final slotRef = slots.doc(booking['slotId'] as String);
      final slotSnapshot = await transaction.get(slotRef);
      if (!slotSnapshot.exists) {
        throw StateError('The reserved time slot could not be released.');
      }
      final slot = slotSnapshot.data()!;
      if (slot['bookingId'] != bookingId) {
        throw StateError('The booking no longer owns its reserved slot.');
      }

      transaction.update(bookingRef, {
        'bookingStatus': 'cancelled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      transaction.update(slotRef, {
        'status': 'available',
        'bookingId': null,
        'customerId': null,
      });
    });
  }

  Future<void> updateBookingStatus(String bookingId, String status) async {
    if (!['confirmed', 'completed', 'cancelled'].contains(status)) {
      throw ArgumentError.value(status, 'status');
    }
    if (status == 'cancelled') {
      await cancelBooking(bookingId);
      return;
    }
    await bookings.doc(bookingId).update({
      'bookingStatus': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  static String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}'
      '${date.month.toString().padLeft(2, '0')}'
      '${date.day.toString().padLeft(2, '0')}';

  static String timeKey(int minuteOfDay) =>
      '${(minuteOfDay ~/ 60).toString().padLeft(2, '0')}'
      '${(minuteOfDay % 60).toString().padLeft(2, '0')}';

  static String slotId(String barberId, String date, String time) =>
      '${barberId}_${date}_$time';
}

extension on FavoriteKind {
  String get field => switch (this) {
    FavoriteKind.shop => 'favoriteShopIds',
    FavoriteKind.service => 'favoriteServiceIds',
    FavoriteKind.barber => 'favoriteBarberIds',
  };
}

class TimeOfDayRange {
  const TimeOfDayRange({required this.start, required this.end});

  final TimeOfDayValue start;
  final TimeOfDayValue end;
}

class TimeOfDayValue {
  const TimeOfDayValue(this.hour, this.minute);

  final int hour;
  final int minute;
}
