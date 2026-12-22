import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:waket/data/models/event_model.dart';
import 'package:waket/features/vendor/screens/create_event_screen.dart';
import 'package:waket/features/vendor/screens/live_duty_dashboard.dart';
import 'package:waket/features/vendor/screens/staff_management_screen.dart';
import 'package:waket/features/vendor/screens/vendor_attendance_screen.dart';
import 'package:waket/features/vendor/screens/vendor_notifications_screen.dart';
import 'package:waket/features/vendor/screens/vendor_profile_screen.dart';

class VendorDashboard extends StatefulWidget {
  const VendorDashboard({super.key});

  @override
  State<VendorDashboard> createState() => _VendorDashboardState();
}

class _VendorDashboardState extends State<VendorDashboard> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  @override
  void initState() {
    super.initState();
    final user = auth.currentUser;
    if (user != null) {
      checkAndSendFinalizeNotification(user.uid);
    }
  }

  // ==========================
  // NOTIFICATION TRIGGER FOR FINALIZING
  // ==========================
  Future<void> checkAndSendFinalizeNotification(String vendorId) async {
    try {
      final existingNotif = await firestore
          .collection('vendor_notifications')
          .where('vendorId', isEqualTo: vendorId)
          .where('type', isEqualTo: 'finalize_reminder')
          .get();

      if (existingNotif.docs.isEmpty) {
        await firestore.collection('vendor_notifications').add({
          'vendorId': vendorId,
          'title': 'Finalize Events Required',
          'message':
              'Please check your team attendance and finalize the events.',
          'type': 'finalize_reminder',
          'status': 'unread',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      debugPrint("Error sending finalize notification: $e");
    }
  }

  // ==========================
  // STREAMS & STATS (STRICTLY FILTERED COUNT)
  // ==========================
  // ==========================
  // STREAMS & STATS (SMART FILTERED COUNT)
  // ==========================
  Stream<int> getActiveEventsCount() {
    final vendorId = auth.currentUser!.uid;
    return firestore
        .collection("events")
        .where("vendorId", isEqualTo: vendorId)
        .snapshots()
        .map((snapshot) {
          int count = 0;
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);

          for (var doc in snapshot.docs) {
            final data = doc.data();
            final status = (data["status"] ?? "").toString().toLowerCase();

            // 1. Check if event date has already passed
            Timestamp? eventDateTs = data["eventDate"] as Timestamp?;
            bool isPastEvent = false;
            if (eventDateTs != null) {
              DateTime eventDate = eventDateTs.toDate();
              DateTime cleanEventDate = DateTime(
                eventDate.year,
                eventDate.month,
                eventDate.day,
              );
              if (cleanEventDate.isBefore(today)) {
                isPastEvent = true;
              }
            }

            // 2. Count ONLY if it's explicitly active AND its date has NOT passed
            // This safely ignores completed events and old past events.
            if ((status == "upcoming" ||
                    status == "live" ||
                    status == "active" ||
                    status == "ongoing" ||
                    status == "published") &&
                !isPastEvent &&
                status != "completed") {
              count++;
            }
          }
          return count;
        });
  }

  Stream<int> getVendorWaiterCount() {
    final vendorId = auth.currentUser!.uid;
    return firestore
        .collection("vendor_waiters")
        .where("vendorId", isEqualTo: vendorId)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  // ==========================
  // ATTENDANCE & PAYMENT ACTION
  // ==========================
  Future<void> _markAttendanceAction(
    BuildContext context,
    String assignmentId,
    String waiterId,
    String eventName,
    double waiterRate,
    bool isPresent,
  ) async {
    try {
      if (isPresent) {
        await firestore
            .collection("event_assignments")
            .doc(assignmentId)
            .update({
              "attendanceStatus": "present",
              "status": "completed",
              "dutyStatus": "completed",
              "updatedAt": FieldValue.serverTimestamp(),
            });

        await firestore.collection("waiter_transactions").add({
          "waiterId": waiterId,
          "amount": waiterRate,
          "type": "credit",
          "mode": "system_auto",
          "title": "Duty Earning",
          "subtitle": eventName,
          "timestamp": FieldValue.serverTimestamp(),
        });

        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Marked PRESENT. Payment credited to waiter."),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        await firestore
            .collection("event_assignments")
            .doc(assignmentId)
            .update({
              "attendanceStatus": "absent",
              "status": "absent",
              "dutyStatus": "absent",
              "updatedAt": FieldValue.serverTimestamp(),
            });

        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Marked ABSENT. Logged permanently for records."),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Error updating attendance: $e"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ==========================
  // BUILD METHOD
  // ==========================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: _buildAppBar(context),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildVendorWelcomeCard(),
            const SizedBox(height: 24),
            _buildBentoGrid(),
            const SizedBox(height: 24),
            _buildQuickActions(context),
            const SizedBox(height: 28),
            _buildSectionHeader(Icons.sensors, "Live Attendance"),
            const SizedBox(height: 12),
            _buildLiveAttendanceCard(),
            const SizedBox(height: 28),
            _buildSectionHeader(Icons.history, "Recent Activity"),
            const SizedBox(height: 12),
            _buildRecentActivity(),
            const SizedBox(height: 28),
            _buildSectionHeader(Icons.track_changes, "Event Duty Tracking"),
            const SizedBox(height: 12),
            _buildEventDutyList(),
            const SizedBox(height: 28),
            _buildReportCard(),
            const SizedBox(height: 100),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF003EC7),
        elevation: 4,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          "Create Event",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const CreateEventScreen()),
          );
        },
      ),
    );
  }

  // ==========================
  // DYNAMIC WELCOME BANNER WIDGET
  // ==========================
  Widget _buildVendorWelcomeCard() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const SizedBox.shrink();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        String vendorName = "Vendor";
        String companyName = "Service Provider";

        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>;
          vendorName = data["name"] ?? "Vendor";
          companyName = data["companyName"] ?? "Service Provider";
        }

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 55,
                height: 55,
                decoration: BoxDecoration(
                  color: const Color(0xFF003EC7).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.store,
                  color: Color(0xFF003EC7),
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome back,\n$vendorName',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F2024),
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      companyName,
                      style: const TextStyle(
                        color: Color(0xFF737688),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================
  // UI BUILDERS & WIDGETS
  // ==========================
  Widget _buildSectionHeader(IconData icon, String title) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF003EC7), size: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1F2024),
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions(BuildContext context) {
    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _actionPill(
            context: context,
            icon: Icons.person_add_alt_1,
            label: "Assign Staff",
            color: const Color(0xFF003EC7),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => StaffManagementScreen(
                    initialTab: 0,
                    event: EventModel(
                      id: '',
                      eventName: '',
                      eventDate: DateTime.now(),
                      location: '',
                      waiterRequired: 0,
                      waiterRate: 0,
                      assignedCount: 0,
                      status: '',
                      vendorId: '',
                      category: '',
                      startTime: '',
                      endTime: '',
                      estimatedBudget: 0,
                      createdAt: null,
                      updatedAt: null,
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 12),
          _actionPill(
            context: context,
            icon: Icons.fact_check_outlined,
            label: "Attendance",
            color: const Color(0xFF059669),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const VendorAttendanceScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _actionPill({
    required BuildContext context,
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentActivity() {
    final vendorId = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("vendor_notifications")
          .where("vendorId", isEqualTo: vendorId)
          .orderBy("createdAt", descending: true)
          .limit(5)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.data!.docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: _cardDecoration(),
            child: const Center(
              child: Text(
                "No Recent Activity",
                style: TextStyle(color: Colors.grey),
              ),
            ),
          );
        }

        return Container(
          decoration: _cardDecoration(),
          child: Column(
            children: snapshot.data!.docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: CircleAvatar(
                  backgroundColor: const Color(
                    0xFF003EC7,
                  ).withValues(alpha: 0.1),
                  child: const Icon(
                    Icons.notifications,
                    color: Color(0xFF003EC7),
                    size: 18,
                  ),
                ),
                title: Text(
                  data["title"] ?? "Notification",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  data["message"] ?? "",
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  // ==========================
  // LIVE ATTENDANCE CARD WITH PRESENT / ABSENT
  // ==========================
  Widget _buildLiveAttendanceCard() {
    final vendorId = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("event_assignments")
          .where("vendorId", isEqualTo: vendorId)
          .where("status", isEqualTo: "live")
          .where("dutyStatus", isEqualTo: "on_duty")
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        if (snapshot.data!.docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: _cardDecoration(),
            child: const Center(
              child: Text(
                "No Live Duty Currently",
                style: TextStyle(color: Colors.grey),
              ),
            ),
          );
        }

        final docs = snapshot.data!.docs;

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>;
            final assignmentId = doc.id;
            final waiterId = data["waiterId"] ?? "";
            final eventId = data["eventId"] ?? "";
            final eventName = data["eventName"] ?? "Event";
            final waiterName = data["waiterName"] ?? "Waiter";
            final double waiterRate = ((data["waiterRate"] ?? 0) as num)
                .toDouble();

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.green.shade400, width: 1.5),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.1),
                    blurRadius: 15,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.circle, color: Colors.white, size: 8),
                            SizedBox(width: 4),
                            Text(
                              "LIVE",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                letterSpacing: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  LiveDutyDashboard(eventId: eventId),
                            ),
                          );
                        },
                        child: const Text(
                          "View All →",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF003EC7),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    eventName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.person, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(
                        "Waiter: $waiterName",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _markAttendanceAction(
                            context,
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
                          onPressed: () => _markAttendanceAction(
                            context,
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
    );
  }

  // ==========================
  // EVENT DUTY LIST (FILTERED FOR ACTIVE/UPCOMING ONLY)
  // ==========================
  Widget _buildEventDutyList() {
    final vendorId = FirebaseAuth.instance.currentUser!.uid;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection("events")
          .where("vendorId", isEqualTo: vendorId)
          .orderBy("eventDate", descending: false)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        // Filter out completed/cancelled events locally to match the active list requirements
        final activeDocs = snapshot.data!.docs
            .where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              final status = (data["status"] ?? "").toString().toLowerCase();
              return status == "upcoming" ||
                  status == "live" ||
                  status == "active" ||
                  status == "ongoing";
            })
            .take(5)
            .toList();

        if (activeDocs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: _cardDecoration(),
            child: const Center(
              child: Text(
                "No Active Events",
                style: TextStyle(color: Colors.grey),
              ),
            ),
          );
        }

        return Column(
          children: activeDocs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final assigned = data["assignedCount"] ?? 0;
            final required = data["waiterRequired"] ?? 0;

            return _dutyItem(
              data["eventName"] ?? "Event",
              "₹${data["waiterRate"] ?? 0}",
              "$assigned / $required Assigned",
            );
          }).toList(),
        );
      },
    );
  }

  Widget _dutyItem(String title, String rate, String subtitle) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.people_alt_outlined,
                    size: 14,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF003EC7).withOpacity(0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              rate,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: Color(0xFF003EC7),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReportCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.analytics, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Analytics & Reports",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  "Track your monthly earnings & metrics",
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 16),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: const Color.fromARGB(255, 255, 255, 255),
      elevation: 0,
      automaticallyImplyLeading: false,
      title: const Text(
        "WAKET",
        style: TextStyle(
          color: Color(0xFF003EC7),
          fontSize: 22,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
        ),
      ),
      actions: [
        InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => StaffManagementScreen(
                  initialTab: 1,
                  event: EventModel(
                    id: '',
                    eventName: '',
                    eventDate: DateTime.now(),
                    location: '',
                    waiterRequired: 0,
                    waiterRate: 0,
                    assignedCount: 0,
                    status: '',
                    vendorId: '',
                    category: '',
                    startTime: '',
                    endTime: '',
                    estimatedBudget: 0,
                    createdAt: null,
                    updatedAt: null,
                  ),
                ),
              ),
            );
          },
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.person_add_alt_1,
                  color: Color(0xFF003EC7),
                  size: 22,
                ),
                Text(
                  "Add waiter",
                  style: TextStyle(
                    fontSize: 10,
                    color: Color.fromARGB(255, 15, 15, 15),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('vendor_notifications')
              .where(
                'vendorId',
                isEqualTo: FirebaseAuth.instance.currentUser?.uid ?? '',
              )
              .where('status', whereIn: ['unread', 'pending'])
              .snapshots(),
          builder: (context, notifSnapshot) {
            int unreadCount = notifSnapshot.hasData
                ? notifSnapshot.data!.docs.length
                : 0;

            return IconButton(
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text(
                  '$unreadCount',
                  style: const TextStyle(fontSize: 10, color: Colors.white),
                ),
                backgroundColor: Colors.red,
                child: const Icon(
                  Icons.notifications_none,
                  color: Color(0xFF1F2024),
                ),
              ),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const VendorNotificationScreen(),
                  ),
                );
              },
            );
          },
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16, left: 4),
          child: GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const VendorProfileScreen()),
              );
            },
            child: const CircleAvatar(
              radius: 16,
              backgroundImage: NetworkImage('https://i.pravatar.cc/150?img=11'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoGrid() {
    return Row(
      children: [
        Expanded(
          child: StreamBuilder<int>(
            stream: getActiveEventsCount(),
            builder: (context, snapshot) {
              return _bentoBox(
                "ACTIVE EVENTS",
                (snapshot.data ?? 0).toString(),
                "Live & Upcoming",
                true,
              );
            },
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: StreamBuilder<int>(
            stream: getVendorWaiterCount(),
            builder: (context, snapshot) {
              return _bentoBox(
                "TOTAL WAITERS ",
                (snapshot.data ?? 0).toString(),
                "Team Members",
                false,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _bentoBox(
    String title,
    String value,
    String subtitle,
    bool isPrimary,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: isPrimary
            ? const LinearGradient(
                colors: [Color(0xFF003EC7), Color(0xFF3B82F6)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : const LinearGradient(colors: [Colors.white, Colors.white]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isPrimary
                ? const Color(0xFF003EC7).withOpacity(0.3)
                : Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: isPrimary ? null : Border.all(color: const Color(0xFFE2E2E5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              color: isPrimary ? Colors.white70 : Colors.grey.shade600,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              color: isPrimary ? Colors.white : const Color(0xFF1F2024),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 11,
              color: isPrimary ? Colors.white70 : Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.03),
          blurRadius: 10,
          offset: const Offset(0, 4),
        ),
      ],
      border: Border.all(color: Colors.grey.shade100),
    );
  }
}
