import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:waket/data/models/user_model.dart';
import 'package:waket/data/models/vendor_waiter_model.dart';

import '../data/models/event_model.dart';

class VendorProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = false;

  bool get isLoading => _isLoading;

  void _setLoading(bool value) {
    _isLoading = value;

    notifyListeners();
  }

  // CREATE EVENT

  Future<bool> createEvent(EventModel event) async {
    print("CREATE EVENT FUNCTION CALLED");
    _setLoading(true);

    try {
      final doc = _firestore.collection("events").doc();

      await doc.set({
        ...event.toMap(),

        "id": doc.id,

        "updatedAt": FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      debugPrint("Create Event Error $e");

      return false;
    } finally {
      _setLoading(false);
    }
  }

  // GET EVENTS

  Stream<List<EventModel>> getVendorEvents(String vendorId) {
    return _firestore
        .collection("events")
        .where("vendorId", isEqualTo: vendorId)
        .orderBy("createdAt", descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => EventModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  // SEARCH WAITER BY MOBILE

  Future<UserModel?> searchWaiterByPhone(String phone) async {
    try {
      final cleanPhone = phone.trim();

      final result = await _firestore
          .collection("users")
          .where("phone", isEqualTo: cleanPhone)
          .where("role", isEqualTo: "waiter")
          .limit(1)
          .get();

      if (result.docs.isNotEmpty) {
        return UserModel.fromMap(
          result.docs.first.data(),

          result.docs.first.id,
        );
      }

      return null;
    } catch (e) {
      debugPrint("Search Error $e");

      return null;
    }
  }

  // ADD WAITER + SEND REQUEST

  Future<bool> sendWaiterRequest({
    required String vendorId,
    required UserModel waiter,
    required String eventId,
    required EventModel eventData,
  }) async {
    try {
      // Check pending request
      final existingRequest = await _firestore
          .collection("requests")
          .where("vendorId", isEqualTo: vendorId)
          .where("waiterId", isEqualTo: waiter.uid)
          .where("status", isEqualTo: "pending")
          .get();

      if (existingRequest.docs.isNotEmpty) {
        return false;
      }

      // Get vendor details
      final vendorDoc = await _firestore
          .collection("users")
          .doc(vendorId)
          .get();

      final vendorData = vendorDoc.data()!;

      final vendorName =
          vendorData["companyName"] ?? vendorData["name"] ?? "Vendor";

      // Create request
      await _firestore.collection("requests").add({
        "vendorId": vendorId,
        "vendorName": vendorName,

        "waiterId": waiter.uid,
        "waiterName": waiter.name,
        "phone": waiter.phone,

        "eventId": eventId,

        "title": "Team Invitation",

        "message": "$vendorName invited you to join their team.",

        "type": "team_request",

        "status": "pending",

        "createdAt": FieldValue.serverTimestamp(),

        "respondedAt": null,
      });

      return true;
    } catch (e) {
      debugPrint("Send Request Error : $e");
      return false;
    }
  }

  // ASSIGN MULTIPLE WAITERS

  Future<bool> assignMultipleWaiters(
    EventModel event,
    String vendorId,
    List<VendorWaiterModel> waiters,
  ) async {
    try {
      WriteBatch batch = _firestore.batch();

      final vendorDoc = await _firestore
          .collection("users")
          .doc(vendorId)
          .get();

      final vendorData = vendorDoc.data() ?? {};

      final vendorName =
          vendorData["companyName"] ?? vendorData["name"] ?? "Vendor";

      for (final waiter in waiters) {
        final assignmentRef = _firestore.collection("event_assignments").doc();

        final notificationRef = _firestore
            .collection("waiter_notifications")
            .doc();

        // EVENT ASSIGNMENT

        batch.set(assignmentRef, {
          "assignmentId": assignmentRef.id,

          "eventId": event.id,

          "eventName": event.eventName,

          "vendorId": vendorId,

          "vendorName": vendorName,

          "waiterId": waiter.waiterId,

          "waiterName": waiter.waiterName,

          "phone": waiter.phone,

          "category": event.category,

          "location": event.location,

          "eventDate": Timestamp.fromDate(event.eventDate),

          "startTime": event.startTime,

          "endTime": event.endTime,

          "waiterRate": event.waiterRate,

          // WAITING FOR WAITER RESPONSE
          "status": "pending_acceptance",

          // INITIAL DUTY STATE
          "dutyStatus": "assigned",

          "attendanceStatus": "pending",

          "assignedAt": FieldValue.serverTimestamp(),

          "acceptedAt": null,

          "rejectedAt": null,

          "checkedInAt": null,

          "checkedOutAt": null,

          "paymentStatus": "pending",

          "createdAt": FieldValue.serverTimestamp(),

          "updatedAt": FieldValue.serverTimestamp(),
        });

        // WAITER NOTIFICATION

        batch.set(notificationRef, {
          "notificationId": notificationRef.id,

          "assignmentId": assignmentRef.id,

          "eventId": event.id,

          "eventName": event.eventName,

          "vendorId": vendorId,

          "vendorName": vendorName,

          "waiterId": waiter.waiterId,

          "waiterName": waiter.waiterName,

          "title": "New Duty Request",

          "message": "$vendorName assigned you ${event.eventName}",

          "type": "event_assignment",

          "status": "pending",

          "createdAt": FieldValue.serverTimestamp(),
        });
      }

      await batch.commit();

      await _firestore.collection("events").doc(event.id).update({
        "assignedCount": FieldValue.increment(waiters.length),

        "updatedAt": FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      debugPrint("Assignment Error : $e");

      return false;
    }
  }

  Future<void> acceptDuty(String assignmentId) async {
    await _firestore.collection("event_assignments").doc(assignmentId).update({
      "status": "accepted",

      "dutyStatus": "assigned",

      "acceptedAt": FieldValue.serverTimestamp(),

      "updatedAt": FieldValue.serverTimestamp(),
    });
  }

  Stream<List<VendorWaiterModel>> getVendorTeam(String vendorId) {
    return _firestore
        .collection("vendor_waiters")
        .where("vendorId", isEqualTo: vendorId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => VendorWaiterModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }
}
