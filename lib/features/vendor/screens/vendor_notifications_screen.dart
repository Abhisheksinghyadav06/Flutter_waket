// TODO Implement this library.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class VendorNotificationScreen extends StatelessWidget {
  const VendorNotificationScreen({super.key});

  IconData _getIcon(String type) {
    switch (type) {
      case "team_accept":
        return Icons.group_add;

      case "team_reject":
        return Icons.person_remove;

      case "assignment":
        return Icons.assignment_turned_in;

      case "attendance":
        return Icons.fact_check;

      case "checkout":
        return Icons.logout;

      default:
        return Icons.notifications;
    }
  }

  Color _getColor(String type) {
    switch (type) {
      case "team_accept":
        return Colors.green;

      case "team_reject":
        return Colors.red;

      case "assignment":
        return Colors.blue;

      case "attendance":
        return Colors.orange;

      case "checkout":
        return Colors.purple;

      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vendorId = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: const Color(0xffF7F8FC),

      appBar: AppBar(
        title: const Text("Vendor Notifications"),
        centerTitle: true,
      ),

      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("vendor_notifications")
            .where("vendorId", isEqualTo: vendorId)
            .orderBy("createdAt", descending: true)
            .snapshots(),

        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none, size: 80, color: Colors.grey),
                  SizedBox(height: 20),
                  Text("No Notifications Yet", style: TextStyle(fontSize: 18)),
                ],
              ),
            );
          }

          final notifications = snapshot.data!.docs;

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final data = notifications[index].data() as Map<String, dynamic>;

              return Card(
                elevation: 3,
                margin: const EdgeInsets.only(bottom: 12),

                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _getColor(data["type"]).withOpacity(.15),

                    child: Icon(
                      _getIcon(data["type"]),
                      color: _getColor(data["type"]),
                    ),
                  ),

                  title: Text(
                    data["title"] ?? "",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),

                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 5),

                      Text(data["message"] ?? ""),

                      const SizedBox(height: 6),

                      Text(
                        data["status"] == "unread" ? "NEW" : "READ",
                        style: TextStyle(
                          color: data["status"] == "unread"
                              ? Colors.red
                              : Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),

                  trailing: const Icon(Icons.arrow_forward_ios, size: 16),

                  onTap: () async {
                    await FirebaseFirestore.instance
                        .collection("vendor_notifications")
                        .doc(notifications[index].id)
                        .update({"status": "read"});
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
