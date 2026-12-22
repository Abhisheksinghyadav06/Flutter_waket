import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class WaiterCheckoutScreen extends StatefulWidget {
  final String assignmentId;

  const WaiterCheckoutScreen({super.key, required this.assignmentId});

  @override
  State<WaiterCheckoutScreen> createState() => _WaiterCheckoutScreenState();
}

class _WaiterCheckoutScreenState extends State<WaiterCheckoutScreen> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  Future<void> checkOut(Map<String, dynamic> data) async {
    try {
      await firestore
          .collection("event_assignments")
          .doc(widget.assignmentId)
          .update({
            // WAITING FOR VENDOR APPROVAL
            "status": "waiting_approval",

            "dutyStatus": "waiting_approval",

            "checkedOutAt": FieldValue.serverTimestamp(),

            "updatedAt": FieldValue.serverTimestamp(),
          });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Checkout request sent to vendor")),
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
          "Checkout",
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

          final attendance = data["attendanceStatus"] ?? "pending";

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

                      const SizedBox(height: 12),

                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 18),

                          const SizedBox(width: 8),

                          Text(data["location"] ?? "Location"),
                        ],
                      ),

                      const SizedBox(height: 15),

                      Row(
                        children: [
                          const Text(
                            "Duty : ",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),

                          Text(
                            dutyStatus.replaceAll("_", " ").toUpperCase(),

                            style: TextStyle(
                              color: dutyStatus == "on_duty"
                                  ? Colors.green
                                  : Colors.orange,

                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      Row(
                        children: [
                          const Text(
                            "Attendance : ",

                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),

                          Text(
                            attendance.toUpperCase(),

                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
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
                      backgroundColor: Colors.red,

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),

                    onPressed: dutyStatus == "on_duty"
                        ? () {
                            checkOut(data);
                          }
                        : null,

                    child: Text(
                      dutyStatus == "on_duty" ? "CHECK OUT" : "DUTY NOT LIVE",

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
