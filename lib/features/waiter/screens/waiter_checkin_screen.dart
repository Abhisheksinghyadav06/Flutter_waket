import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class WaiterCheckInScreen extends StatefulWidget {
  final String assignmentId;
  final Map<String, dynamic> eventData;

  const WaiterCheckInScreen({
    super.key,
    required this.assignmentId,
    required this.eventData,
  });

  @override
  State<WaiterCheckInScreen> createState() => _WaiterCheckInScreenState();
}

class _WaiterCheckInScreenState extends State<WaiterCheckInScreen> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  bool loading = false;

  Future<void> checkIn() async {
    try {
      final assignmentRef = firestore
          .collection("event_assignments")
          .doc(widget.assignmentId);

      final assignmentSnap = await assignmentRef.get();

      if (!assignmentSnap.exists) {
        throw Exception("Assignment not found");
      }

      final data = assignmentSnap.data()!;

      final eventId = data["eventId"];

      // UPDATE WAITER ASSIGNMENT
      await assignmentRef.update({
        "status": "live",

        "dutyStatus": "on_duty",

        "checkedInAt": FieldValue.serverTimestamp(),

        "updatedAt": FieldValue.serverTimestamp(),
      });

      // UPDATE EVENT
      await firestore.collection("events").doc(eventId).update({
        "status": "live",

        "eventStatus": "on_duty",

        "checkedInCount": FieldValue.increment(1),

        "updatedAt": FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Duty Started Successfully")),
      );

      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF9F9FC),

      appBar: AppBar(
        title: const Text(
          "Check In",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),

      body: StreamBuilder<DocumentSnapshot>(
        stream: firestore
            .collection("event_assignments")
            .doc(widget.assignmentId)
            .snapshots(),

        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;

          final dutyStatus = data["dutyStatus"] ?? "assigned";

          return Padding(
            padding: const EdgeInsets.all(20),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Container(
                  padding: const EdgeInsets.all(20),

                  decoration: BoxDecoration(
                    color: Colors.white,

                    borderRadius: BorderRadius.circular(15),
                  ),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        data["eventName"] ?? "Event",

                        style: const TextStyle(
                          fontSize: 22,

                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 15),

                      Text("📍 ${data["location"] ?? ""}"),

                      const SizedBox(height: 15),

                      Text(
                        "Duty Status : "
                        "${dutyStatus.toUpperCase()}",

                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),

                const Spacer(),

                SizedBox(
                  width: double.infinity,

                  height: 55,

                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),

                    onPressed: dutyStatus == "on_duty" ? null : checkIn,

                    child: loading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            dutyStatus == "on_duty"
                                ? "DUTY STARTED"
                                : "CHECK IN",

                            style: const TextStyle(
                              color: Colors.white,

                              fontSize: 16,

                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
