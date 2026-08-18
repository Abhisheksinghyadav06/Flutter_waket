import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class VendorAttendanceScreen extends StatefulWidget {
  const VendorAttendanceScreen({super.key});

  @override
  State<VendorAttendanceScreen> createState() => _VendorAttendanceScreenState();
}

class _VendorAttendanceScreenState extends State<VendorAttendanceScreen> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  final FirebaseAuth auth = FirebaseAuth.instance;

  Future<void> markAttendance({
    required String assignmentId,
    required String eventId,
    required bool present,
  }) async {
    try {
      final assignmentRef = firestore
          .collection("event_assignments")
          .doc(assignmentId);

      final assignmentSnap = await assignmentRef.get();

      if (!assignmentSnap.exists) {
        return;
      }

      final data = assignmentSnap.data()!;

      // prevent duplicate marking

      if (data["attendanceStatus"] != "pending") {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Attendance already marked")),
        );

        return;
      }

      await assignmentRef.update({
        "attendanceStatus": present ? "present" : "absent",

        "paymentStatus": present ? "paid" : "not_paid",

        "status": "completed",

        "dutyStatus": present ? "completed" : "absent",

        "completedAt": FieldValue.serverTimestamp(),

        "updatedAt": FieldValue.serverTimestamp(),
      });

      // update event counter

      if (eventId.isNotEmpty) {
        await firestore.collection("events").doc(eventId).update({
          present ? "checkedInCount" : "absentCount": FieldValue.increment(1),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: present ? Colors.green : Colors.red,

          content: Text(
            present ? "Waiter marked PRESENT" : "Waiter marked ABSENT",
          ),
        ),
      );
    } catch (e) {
      debugPrint("Attendance Error : $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendorId = auth.currentUser?.uid;

    if (vendorId == null) {
      return const Scaffold(body: Center(child: Text("Vendor not logged in")));
    }

    return Scaffold(
      appBar: AppBar(title: const Text("Vendor Attendance"), centerTitle: true),

      body: StreamBuilder<QuerySnapshot>(
        stream: firestore
            .collection("event_assignments")
            .where("vendorId", isEqualTo: vendorId)
            .where("dutyStatus", isEqualTo: "on_duty")
            .snapshots(),

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text(snapshot.error.toString()));
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                "No live waiter attendance",

                style: TextStyle(fontSize: 16),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),

            itemCount: docs.length,

            itemBuilder: (context, index) {
              final doc = docs[index];

              final data = doc.data() as Map<String, dynamic>;

              return Card(
                elevation: 3,

                margin: const EdgeInsets.only(bottom: 15),

                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),

                child: Padding(
                  padding: const EdgeInsets.all(16),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,

                        children: [
                          Text(
                            data["waiterName"] ?? "Waiter",

                            style: const TextStyle(
                              fontSize: 18,

                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,

                              vertical: 5,
                            ),

                            decoration: BoxDecoration(
                              color: Colors.green.shade100,

                              borderRadius: BorderRadius.circular(20),
                            ),

                            child: const Text(
                              "LIVE",

                              style: TextStyle(
                                color: Colors.green,

                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      Text("Event : ${data["eventName"] ?? ""}"),

                      Text("Location : ${data["location"] ?? ""}"),

                      Text("Rate : ₹${data["waiterRate"] ?? 0}"),

                      if (data["checkedInAt"] != null)
                        Text(
                          "Check In : ${DateFormat("dd MMM yyyy hh:mm a").format((data["checkedInAt"] as Timestamp).toDate())}",
                        ),

                      const SizedBox(height: 18),

                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                              ),

                              onPressed: () {
                                markAttendance(
                                  assignmentId: doc.id,

                                  eventId: data["eventId"],

                                  present: true,
                                );
                              },

                              child: const Text(
                                "PRESENT",

                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ),

                          const SizedBox(width: 12),

                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                              ),

                              onPressed: () {
                                markAttendance(
                                  assignmentId: doc.id,

                                  eventId: data["eventId"],

                                  present: false,
                                );
                              },

                              child: const Text(
                                "ABSENT",

                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
