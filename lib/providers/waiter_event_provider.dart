import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../data/models/assignment_model.dart';

class WaiterEventProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = false;

  bool get isLoading => _isLoading;

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  /// ==========================
  /// MY EVENTS
  /// ==========================

  Stream<List<AssignmentModel>> getMyEvents(String waiterId) {
    return _firestore
        .collection("event_assignments")
        .where("waiterId", isEqualTo: waiterId)
        .where("status", whereIn: ["accepted", "on_duty", "completed"])
        .orderBy("eventDate")
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AssignmentModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// ==========================
  /// UPCOMING EVENTS
  /// ==========================

  Stream<List<AssignmentModel>> getUpcomingEvents(String waiterId) {
    return _firestore
        .collection("event_assignments")
        .where("waiterId", isEqualTo: waiterId)
        .where("status", isEqualTo: "accepted")
        .orderBy("eventDate")
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AssignmentModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// ==========================
  /// ON DUTY EVENTS
  /// ==========================

  Stream<List<AssignmentModel>> getOnDutyEvents(String waiterId) {
    return _firestore
        .collection("event_assignments")
        .where("waiterId", isEqualTo: waiterId)
        .where("status", isEqualTo: "on_duty")
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AssignmentModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// ==========================
  /// COMPLETED EVENTS
  /// ==========================

  Stream<List<AssignmentModel>> getCompletedEvents(String waiterId) {
    return _firestore
        .collection("event_assignments")
        .where("waiterId", isEqualTo: waiterId)
        .where("status", isEqualTo: "completed")
        .orderBy("checkedOutAt", descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AssignmentModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// ==========================
  /// CHECK IN
  /// ==========================

  Future<bool> checkIn(String assignmentId) async {
    _setLoading(true);

    try {
      await _firestore
          .collection("event_assignments")
          .doc(assignmentId)
          .update({
            "status": "on_duty",
            "checkedInAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
          });

      return true;
    } catch (e) {
      debugPrint("Check In Error : $e");
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// ==========================
  /// CHECK OUT
  /// ==========================

  Future<bool> checkOut(String assignmentId) async {
    _setLoading(true);

    try {
      await _firestore
          .collection("event_assignments")
          .doc(assignmentId)
          .update({
            "status": "completed",
            "checkedOutAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
          });

      return true;
    } catch (e) {
      debugPrint("Check Out Error : $e");
      return false;
    } finally {
      _setLoading(false);
    }
  }

  /// ==========================
  /// UPDATE PAYMENT
  /// ==========================

  Future<void> updatePaymentStatus(String assignmentId, String status) async {
    await _firestore.collection("event_assignments").doc(assignmentId).update({
      "paymentStatus": status,
      "updatedAt": FieldValue.serverTimestamp(),
    });
  }

  /// ==========================
  /// EVENT DETAILS
  /// ==========================

  Future<AssignmentModel?> getEventDetails(String assignmentId) async {
    try {
      final doc = await _firestore
          .collection("event_assignments")
          .doc(assignmentId)
          .get();

      if (!doc.exists) return null;

      return AssignmentModel.fromMap(doc.data()!, doc.id);
    } catch (e) {
      debugPrint(e.toString());
      return null;
    }
  }
}
