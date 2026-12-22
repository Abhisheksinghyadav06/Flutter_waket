import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class LiveDutyDashboard extends StatefulWidget {
  final String eventId;

  const LiveDutyDashboard({super.key, required this.eventId});

  @override
  State<LiveDutyDashboard> createState() => _LiveDutyDashboardState();
}

class _LiveDutyDashboardState extends State<LiveDutyDashboard> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Mark Attendance (Present / Absent)
  Future<void> _updateAttendance(
    String assignmentId,
    String waiterId,
    String eventName,
    double waiterRate,
    bool isPresent,
  ) async {
    try {
      if (isPresent) {
        await _firestore
            .collection("event_assignments")
            .doc(assignmentId)
            .update({
              "attendanceStatus": "present",
              "status": "completed",
              "dutyStatus": "completed",
              "updatedAt": FieldValue.serverTimestamp(),
            });

        // Credit transaction to waiter's wallet
        await _firestore.collection("waiter_transactions").add({
          "waiterId": waiterId,
          "amount": waiterRate,
          "type": "credit",
          "mode": "system_auto",
          "title": "Duty Earning",
          "subtitle": eventName,
          "timestamp": FieldValue.serverTimestamp(),
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Marked PRESENT & credited wallet."),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        await _firestore
            .collection("event_assignments")
            .doc(assignmentId)
            .update({
              "attendanceStatus": "absent",
              "status": "absent",
              "dutyStatus": "absent",
              "updatedAt": FieldValue.serverTimestamp(),
            });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Marked ABSENT."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  // Dialog to Search and Manually Add a Waiter to this Event
  void _showAddWaiterDialog(
    BuildContext context,
    String vendorId,
    Map<String, dynamic> eventDetails,
  ) {
    String searchQuery = "";

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text(
            "Add Waiter Manually",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 400,
            child: Column(
              children: [
                TextField(
                  decoration: const InputDecoration(
                    labelText: "Search by Name or Phone",
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (val) {
                    setDialogState(() {
                      searchQuery = val.trim().toLowerCase();
                    });
                  },
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _firestore
                        .collection("vendor_waiters")
                        .where("vendorId", isEqualTo: vendorId)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      final waiters = snapshot.data!.docs.where((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final name = (data["name"] ?? data["waiterName"] ?? "")
                            .toString()
                            .toLowerCase();
                        final phone = (data["phone"] ?? "")
                            .toString()
                            .toLowerCase();
                        if (searchQuery.isEmpty) return true;
                        return name.contains(searchQuery) ||
                            phone.contains(searchQuery);
                      }).toList();

                      if (waiters.isEmpty) {
                        return const Center(
                          child: Text(
                            "No waiters found.",
                            style: TextStyle(color: Colors.grey),
                          ),
                        );
                      }

                      return ListView.builder(
                        itemCount: waiters.length,
                        itemBuilder: (context, index) {
                          final waiterDoc = waiters[index];
                          final wData =
                              waiterDoc.data() as Map<String, dynamic>;
                          final wId = wData["waiterId"] ?? waiterDoc.id;
                          final wName =
                              wData["name"] ?? wData["waiterName"] ?? "Waiter";
                          final wPhone = wData["phone"] ?? "";

                          return ListTile(
                            leading: const CircleAvatar(
                              child: Icon(Icons.person),
                            ),
                            title: Text(
                              wName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(wPhone),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF003EC7),
                              ),
                              onPressed: () async {
                                // Add to event_assignments
                                await _firestore
                                    .collection("event_assignments")
                                    .add({
                                      "eventId": widget.eventId,
                                      "eventName":
                                          eventDetails["eventName"] ?? "Event",
                                      "vendorId": vendorId,
                                      "waiterId": wId,
                                      "waiterName": wName,
                                      "phone": wPhone,
                                      "waiterRate":
                                          eventDetails["waiterRate"] ?? 0,
                                      "eventDate": eventDetails["eventDate"],
                                      "location":
                                          eventDetails["location"] ?? "",
                                      "status": "live",
                                      "dutyStatus": "on_duty",
                                      "attendanceStatus": "pending",
                                      "assignedAt":
                                          FieldValue.serverTimestamp(),
                                    });

                                if (!context.mounted) return;
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      "$wName added to attendance list!",
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              },
                              child: const Text(
                                "Add",
                                style: TextStyle(color: Colors.white),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Close", style: TextStyle(color: Colors.grey)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vendorId = _auth.currentUser?.uid;
    if (vendorId == null) {
      return const Scaffold(body: Center(child: Text("Vendor not logged in.")));
    }

    return FutureBuilder<DocumentSnapshot>(
      future: _firestore.collection("events").doc(widget.eventId).get(),
      builder: (context, eventSnapshot) {
        final eventData = eventSnapshot.hasData && eventSnapshot.data!.exists
            ? eventSnapshot.data!.data() as Map<String, dynamic>
            : <
                String,
                dynamic
              >{}; // Explicitly define type as Map<String, dynamic>

        return Scaffold(
          backgroundColor: const Color(0xFFF9F9FC),
          appBar: AppBar(
            title: const Text(
              "Live Duty & Attendance",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            backgroundColor: Colors.white,
            elevation: 0,
            iconTheme: const IconThemeData(color: Color(0xFF003EC7)),
            actions: [
              IconButton(
                icon: const Icon(Icons.person_add),
                tooltip: "Add Waiter Manually",
                onPressed: () =>
                    _showAddWaiterDialog(context, vendorId, eventData),
              ),
            ],
          ),
          body: StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection("event_assignments")
                .where("eventId", isEqualTo: widget.eventId)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        "No staff assigned to this event yet.",
                        style: TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: () =>
                            _showAddWaiterDialog(context, vendorId, eventData),
                        icon: const Icon(Icons.person_add),
                        label: const Text("Add Waiter Manually"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF003EC7),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                );
              }

              final assignments = snapshot.data!.docs;

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: assignments.length,
                itemBuilder: (context, index) {
                  final doc = assignments[index];
                  final data = doc.data() as Map<String, dynamic>;
                  final assignmentId = doc.id;
                  final waiterId = data["waiterId"] ?? "";
                  final waiterName = data["waiterName"] ?? "Unknown Waiter";
                  final phone = data["phone"] ?? "No Phone";
                  final attendanceStatus =
                      (data["attendanceStatus"] ?? "pending")
                          .toString()
                          .toUpperCase();
                  final double waiterRate = ((data["waiterRate"] ?? 0) as num)
                      .toDouble();
                  final eventName =
                      eventData["eventName"] ?? data["eventName"] ?? "Event";

                  Color badgeColor = Colors.orange;
                  if (attendanceStatus == "PRESENT") badgeColor = Colors.green;
                  if (attendanceStatus == "ABSENT") badgeColor = Colors.red;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              waiterName,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                attendanceStatus,
                                style: TextStyle(
                                  color: badgeColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.phone,
                              size: 14,
                              color: Colors.grey,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              phone,
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Rate: ₹$waiterRate",
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF003EC7),
                              ),
                            ),
                            Text(
                              "Duty: ${data["dutyStatus"] ?? "Assigned"}"
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () => _updateAttendance(
                                  assignmentId,
                                  waiterId,
                                  eventName,
                                  waiterRate,
                                  true,
                                ),
                                icon: const Icon(Icons.check, size: 16),
                                label: const Text("Present"),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _updateAttendance(
                                  assignmentId,
                                  waiterId,
                                  eventName,
                                  waiterRate,
                                  false,
                                ),
                                icon: const Icon(
                                  Icons.close,
                                  size: 16,
                                  color: Colors.red,
                                ),
                                label: const Text(
                                  "Absent",
                                  style: TextStyle(color: Colors.red),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Colors.red),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: const Color(0xFF003EC7),
            icon: const Icon(Icons.person_add, color: Colors.white),
            label: const Text(
              "Add Waiter Manually",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: () => _showAddWaiterDialog(context, vendorId, eventData),
          ),
        );
      },
    );
  }
}
