import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class EventDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> eventData;
  final String assignmentId;

  const EventDetailsScreen({
    super.key,
    required this.eventData,
    required this.assignmentId,
    required eventId,
  });

  // ==========================
  // EVENT START DATE TIME HELPER
  // ==========================
  DateTime getEventStartDateTime(Timestamp eventDate, String startTime) {
    final date = eventDate.toDate();
    try {
      final parsedTime = DateFormat("h:mm a").parse(startTime);
      return DateTime(
        date.year,
        date.month,
        date.day,
        parsedTime.hour,
        parsedTime.minute,
      );
    } catch (e) {
      return date;
    }
  }

  // ==========================
  // CAN CHECK-IN RULE
  // ==========================
  bool canCheckIn(Map<String, dynamic> duty) {
    final status = (duty["status"] ?? "").toString().toLowerCase();
    if (status != "accepted") {
      return false;
    }

    final eventTime = getEventStartDateTime(
      duty["eventDate"],
      duty["startTime"] ?? "12:00 AM",
    );

    return DateTime.now().isAfter(eventTime);
  }

  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case "pending":
      case "waiting_approval":
        return Colors.orange;
      case "accepted":
        return Colors.blue;
      case "live":
      case "on_duty":
        return Colors.green;
      case "completed":
        return Colors.grey;
      case "rejected":
        return Colors.red;
      default:
        return Colors.black;
    }
  }

  String getStatusText(String status) {
    switch (status.toLowerCase()) {
      case "on_duty":
      case "live":
        return "Live On Duty";
      case "waiting_approval":
        return "Pending Approval";
      default:
        return status[0].toUpperCase() + status.substring(1);
    }
  }

  // ==========================
  // CHECK IN
  // ==========================
  Future<void> checkIn(BuildContext context) async {
    await FirebaseFirestore.instance
        .collection("event_assignments")
        .doc(assignmentId)
        .update({
          "status": "live",
          "dutyStatus": "on_duty",
          "checkedInAt": FieldValue.serverTimestamp(),
          "attendanceStatus": "pending",
          "updatedAt": FieldValue.serverTimestamp(),
        });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Checked In Successfully"),
        backgroundColor: Colors.green,
      ),
    );

    Navigator.pop(context);
  }

  // ==========================
  // CHECK OUT & PAYMENT LOGIC
  // ==========================
  Future<void> checkOut(BuildContext context) async {
    final attendanceStatus = eventData["attendanceStatus"] ?? "pending";
    final waiterRate = (eventData["waiterRate"] ?? 0) as num;
    final waiterId = FirebaseAuth.instance.currentUser?.uid;

    if (attendanceStatus == "present") {
      // 1. Attendance is Marked: Complete duty and issue payment
      await FirebaseFirestore.instance
          .collection("event_assignments")
          .doc(assignmentId)
          .update({
            "status": "completed",
            "dutyStatus": "completed",
            "checkedOutAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
          });

      // Issue automatic payment to wallet
      if (waiterId != null) {
        await FirebaseFirestore.instance.collection("waiter_transactions").add({
          "waiterId": waiterId,
          "amount": waiterRate.toDouble(),
          "type": "credit",
          "mode": "system_auto",
          "title": "Duty Earning",
          "subtitle": eventData["eventName"] ?? "Event Duty",
          "timestamp": FieldValue.serverTimestamp(),
        });
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Duty Completed! Payment added to your wallet."),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      // 2. Attendance NOT Marked: Send for Vendor Approval
      await FirebaseFirestore.instance
          .collection("event_assignments")
          .doc(assignmentId)
          .update({
            "status": "waiting_approval",
            "dutyStatus": "waiting_approval",
            "checkedOutAt": FieldValue.serverTimestamp(),
            "updatedAt": FieldValue.serverTimestamp(),
          });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Sent for approval. Please ask vendor to mark attendance.",
          ),
          backgroundColor: Colors.orange,
        ),
      );
    }

    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final rawStatus = (eventData["status"] ?? "pending")
        .toString()
        .toLowerCase();
    final dutyStatus = (eventData["dutyStatus"] ?? "").toString().toLowerCase();

    // Normalize status for UI rendering
    String displayStatus = rawStatus;
    if (rawStatus == "live" || dutyStatus == "on_duty") {
      displayStatus = "live";
    }

    final eventDate = (eventData["eventDate"] as Timestamp).toDate();

    return Scaffold(
      appBar: AppBar(title: const Text("Event Details"), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            eventData["eventName"] ?? "",
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: getStatusColor(
                              displayStatus,
                            ).withOpacity(.15),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            getStatusText(displayStatus),
                            style: TextStyle(
                              color: getStatusColor(displayStatus),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 25),
                    infoTile(
                      Icons.business,
                      "Vendor",
                      eventData["vendorName"] ?? "",
                    ),
                    infoTile(
                      Icons.category,
                      "Category",
                      eventData["category"] ?? "",
                    ),
                    infoTile(
                      Icons.location_on,
                      "Location",
                      eventData["location"] ?? "",
                    ),
                    infoTile(
                      Icons.calendar_month,
                      "Date",
                      DateFormat("dd MMM yyyy").format(eventDate),
                    ),
                    infoTile(
                      Icons.access_time,
                      "Time",
                      "${eventData["startTime"]} - ${eventData["endTime"]}",
                    ),
                    infoTile(
                      Icons.currency_rupee,
                      "Rate",
                      "₹${eventData["waiterRate"]}",
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 25),
            const Text(
              "Instructions",
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 12),
            instruction("Wear Proper Uniform"),
            instruction("Reach 30 Minutes Before Event"),
            instruction("Carry Your ID Card"),
            instruction("Maintain Professional Behaviour"),
            const SizedBox(height: 35),

            // ==========================
            // DYNAMIC BUTTON ACTIONS
            // ==========================
            if (displayStatus == "accepted")
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  onPressed: canCheckIn(eventData)
                      ? () => checkIn(context)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey.shade400,
                  ),
                  icon: const Icon(Icons.login),
                  label: Text(
                    canCheckIn(eventData)
                        ? "CHECK IN"
                        : "AVAILABLE AT ${eventData["startTime"]}",
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

            if (displayStatus == "live")
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => checkOut(context),
                  icon: const Icon(Icons.logout),
                  label: const Text(
                    "CHECK OUT",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),

            if (displayStatus == "waiting_approval")
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.pending_actions, color: Colors.orange, size: 30),
                    SizedBox(height: 8),
                    Text(
                      "Waiting for Vendor Approval",
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.orange,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      "Vendor needs to mark your attendance before payment is released.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.orange, fontSize: 12),
                    ),
                  ],
                ),
              ),

            if (displayStatus == "completed")
              const Center(
                child: Text(
                  "Duty Completed",
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.grey,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

            if (displayStatus == "rejected")
              const Center(
                child: Text(
                  "Duty Rejected",
                  style: TextStyle(
                    fontSize: 18,
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget infoTile(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        children: [
          Icon(icon, color: Colors.blue),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget instruction(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Colors.green, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15))),
        ],
      ),
    );
  }
}
