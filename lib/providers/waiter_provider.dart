import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../data/models/assignment_model.dart';

class WaiterProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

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
  /// CHECK IN / START DUTY
  /// ==========================

  Future<void> checkIn(String assignmentId) async {
    await _firestore.collection("event_assignments").doc(assignmentId).update({
      "status": "on_duty",
      "dutyStatus": "on_duty",
      "checkedInAt": FieldValue.serverTimestamp(),
      "updatedAt": FieldValue.serverTimestamp(),
    });
  }

  /// ==========================
  /// CHECK OUT
  /// ==========================

  Future<void> checkOut(String assignmentId) async {
    await _firestore.collection("event_assignments").doc(assignmentId).update({
      "checkedOutAt": FieldValue.serverTimestamp(),
      "updatedAt": FieldValue.serverTimestamp(),
    });
  }
}
