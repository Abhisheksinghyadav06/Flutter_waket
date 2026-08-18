import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class WaiterNotificationsScreen extends StatefulWidget {
  const WaiterNotificationsScreen({super.key});

  @override
  State<WaiterNotificationsScreen> createState() =>
      _WaiterNotificationsScreenState();
}

class _WaiterNotificationsScreenState extends State<WaiterNotificationsScreen> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  Future<void> showAcceptDialog(BuildContext context, String vendorName) async {
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text(
            "🎉 Congratulations!",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: Text(
            "You have successfully joined $vendorName's team.\n\n"
            "You will receive:\n\n"
            "✓ New Event Invitations\n"
            "✓ Catering Work\n"
            "✓ Duty Notifications",
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("OK"),
            ),
          ],
        );
      },
    );
  }

  Future<void> showRejectDialog(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Request Rejected"),
          content: const Text("You rejected this request."),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("OK"),
            ),
          ],
        );
      },
    );
  }

  Future<void> updateNotification(
    String notificationId,
    String status,
    Map<String, dynamic> data,
  ) async {
    try {
      final waiterId = auth.currentUser!.uid;
      final type = data["type"] ?? "";

      await firestore
          .collection("waiter_notifications")
          .doc(notificationId)
          .update({
            "status": status,
            "respondedAt": FieldValue.serverTimestamp(),
          });

      if (type == "event_assignment") {
        await firestore
            .collection("event_assignments")
            .doc(data["assignmentId"])
            .update({
              "status": status,
              "dutyStatus": status == "accepted" ? "assigned" : "rejected",
              "attendanceStatus": status == "accepted" ? "pending" : "rejected",
              "acceptedAt": status == "accepted"
                  ? FieldValue.serverTimestamp()
                  : null,
              "rejectedAt": status == "rejected"
                  ? FieldValue.serverTimestamp()
                  : null,
              "respondedAt": FieldValue.serverTimestamp(),
              "updatedAt": FieldValue.serverTimestamp(),
            });

        if (status == "accepted") {
          await firestore.collection("events").doc(data["eventId"]).update({
            "acceptedCount": FieldValue.increment(1),
            "pendingCount": FieldValue.increment(-1),
          });
          if (mounted) {
            await showAcceptDialog(context, data["vendorName"] ?? "Vendor");
          }
        } else {
          await firestore.collection("events").doc(data["eventId"]).update({
            "rejectedCount": FieldValue.increment(1),
            "pendingCount": FieldValue.increment(-1),
          });
          if (mounted) {
            await showRejectDialog(context);
          }
        }

        await firestore.collection("vendor_notifications").add({
          "vendorId": data["vendorId"],
          "waiterId": waiterId,
          "waiterName": data["waiterName"] ?? "Waiter",
          "eventId": data["eventId"],
          "eventName": data["eventName"],
          "title": status == "accepted" ? "Duty Accepted" : "Duty Rejected",
          "message": status == "accepted"
              ? "Waiter accepted ${data["eventName"]} duty"
              : "Waiter rejected ${data["eventName"]} duty",
          "type": "event_assignment_response",
          "status": "unread",
          "createdAt": FieldValue.serverTimestamp(),
        });
        return;
      }

      if (type == "team_request") {
        if (status == "accepted") {
          final existing = await firestore
              .collection("vendor_waiters")
              .where("vendorId", isEqualTo: data["vendorId"])
              .where("waiterId", isEqualTo: waiterId)
              .get();

          if (existing.docs.isEmpty) {
            await firestore.collection("vendor_waiters").add({
              "vendorId": data["vendorId"],
              "waiterId": waiterId,
              "waiterName": data["waiterName"] ?? "Waiter",
              "phone": data["phone"] ?? "",
              "status": "active",
              "joinedAt": FieldValue.serverTimestamp(),
            });
          }
          if (mounted) {
            await showAcceptDialog(context, data["vendorName"] ?? "Vendor");
          }
        } else {
          if (mounted) {
            await showRejectDialog(context);
          }
        }

        await firestore.collection("vendor_notifications").add({
          "vendorId": data["vendorId"],
          "waiterId": waiterId,
          "waiterName": data["waiterName"] ?? "Waiter",
          "title": status == "accepted"
              ? "Team Request Accepted"
              : "Team Request Rejected",
          "message": status == "accepted"
              ? "Waiter accepted your team request"
              : "Waiter rejected your team request",
          "type": "team_request_response",
          "status": "unread",
          "createdAt": FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  IconData getNotificationIcon(String type) {
    switch (type) {
      case "team_request":
        return Icons.group_add;
      case "event_assignment":
        return Icons.event_available;
      case "payment_confirmation":
        return Icons.payments;
      default:
        return Icons.notifications;
    }
  }

  Color getNotificationColor(String type) {
    switch (type) {
      case "team_request":
        return Colors.orange;
      case "event_assignment":
        return Colors.blue;
      case "payment_confirmation":
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiterId = auth.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          "Notifications",
          style: TextStyle(
            color: Color(0xFF003EC7),
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF9F9FC),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('waiter_notifications')
            .where('waiterId', isEqualTo: waiterId)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          final notifs = snapshot.data?.docs ?? [];

          if (notifs.isEmpty) {
            return const Center(
              child: Text(
                "No notifications yet",
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: notifs.length,
            itemBuilder: (context, index) {
              final doc = notifs[index];
              final data = doc.data() as Map<String, dynamic>;
              final String type = data['type'] ?? '';
              final String status = data['status'] ?? 'pending';
              final String title = data['title'] ?? 'Notification';
              final String message = data['message'] ?? data['body'] ?? '';
              final String txId = data['transactionId'] ?? '';
              final double amount = ((data['amount'] ?? 0) as num).toDouble();
              final String vendorId = data['vendorId'] ?? '';
              final String vendorName = data['vendorName'] ?? '';

              final Timestamp? createdAt = data['createdAt'] as Timestamp?;
              final timeStr = createdAt != null
                  ? DateFormat(
                      'dd MMM yyyy, hh:mm a',
                    ).format(createdAt.toDate())
                  : 'Just now';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 5,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: getNotificationColor(
                              type,
                            ).withOpacity(0.1),
                            child: Icon(
                              getNotificationIcon(type),
                              color: getNotificationColor(type),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  timeStr,
                                  style: TextStyle(
                                    color: Colors.grey.shade500,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: status == 'pending'
                                  ? Colors.orange.shade50
                                  : Colors.green.shade50,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              status.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: status == 'pending'
                                    ? Colors.orange.shade800
                                    : Colors.green.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        message,
                        style: const TextStyle(
                          color: Color(0xFF434656),
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (type == 'payment_confirmation' &&
                          status == 'pending') ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () async {
                              if (txId.isNotEmpty) {
                                await FirebaseFirestore.instance
                                    .collection('vendor_transactions')
                                    .doc(txId)
                                    .update({
                                      'paymentStatus': 'paid',
                                      'paidAt': FieldValue.serverTimestamp(),
                                    });
                              }

                              // Explicitly includes vendorId and agencyName for filtering
                              await FirebaseFirestore.instance
                                  .collection('waiter_transactions')
                                  .add({
                                    'waiterId': waiterId,
                                    'vendorId': vendorId,
                                    'agencyName': vendorName,
                                    'vendorName': vendorName,
                                    'amount': amount,
                                    'type': 'credit',
                                    'title': 'Payroll Settled',
                                    'subtitle': message,
                                    'timestamp': FieldValue.serverTimestamp(),
                                  });

                              await firestore
                                  .collection('waiter_notifications')
                                  .doc(doc.id)
                                  .update({'status': 'confirmed'});

                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      "Payment confirmed successfully!",
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: const Text("Confirm Payment Received"),
                          ),
                        ),
                      ] else if (status == 'pending') ...[
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => updateNotification(
                                  doc.id,
                                  'rejected',
                                  data,
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: Colors.red),
                                  foregroundColor: Colors.red,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text("Reject"),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => updateNotification(
                                  doc.id,
                                  'accepted',
                                  data,
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF003EC7),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: const Text("Accept"),
                              ),
                            ),
                          ],
                        ),
                      ],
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
