import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:waket/features/waiter/screens/waiter_profile_tab.dart';
import 'event_details_screen.dart';
import 'waiter_notifications_screen.dart';

class WaiterDashboard extends StatefulWidget {
  const WaiterDashboard({super.key});

  @override
  State<WaiterDashboard> createState() => _WaiterDashboardState();
}

class _WaiterDashboardState extends State<WaiterDashboard> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  Timer? _timer;
  Stream<QuerySnapshot>? _assignmentStream;

  @override
  void initState() {
    super.initState();
    debugPrint("WAITER DASHBOARD OPENED");

    final waiterId = auth.currentUser?.uid;
    if (waiterId != null) {
      _assignmentStream = firestore
          .collection("event_assignments")
          .where("waiterId", isEqualTo: waiterId)
          .snapshots();
    }

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  DateTime getEventStartDateTime(Timestamp eventDate, String startTime) {
    final date = eventDate.toDate();
    try {
      DateTime parsedTime;
      if (startTime.toUpperCase().contains('AM') ||
          startTime.toUpperCase().contains('PM')) {
        parsedTime = DateFormat("h:mm a").parse(startTime);
        return DateTime(
          date.year,
          date.month,
          date.day,
          parsedTime.hour,
          parsedTime.minute,
        );
      } else {
        final parts = startTime.trim().split(':');
        int hour = int.parse(parts[0]);
        int minute = int.parse(
          parts.length > 1 ? parts[1].substring(0, 2) : '0',
        );
        return DateTime(date.year, date.month, date.day, hour, minute);
      }
    } catch (e) {
      try {
        final parts = startTime.trim().split(':');
        int hour = int.parse(parts[0]);
        int minute = int.parse(
          parts.length > 1 ? parts[1].substring(0, 2) : '0',
        );
        return DateTime(date.year, date.month, date.day, hour, minute);
      } catch (_) {
        return date;
      }
    }
  }

  bool canCheckIn(Map<String, dynamic> duty) {
    if (duty["status"] != "accepted") {
      return false;
    }

    final eventTime = getEventStartDateTime(
      duty["eventDate"],
      duty["startTime"] ?? "12:00 AM",
    );

    return DateTime.now().isAfter(eventTime);
  }

  Future<void> checkInDuty(Map<String, dynamic> duty) async {
    try {
      await firestore
          .collection("event_assignments")
          .doc(duty["assignmentId"])
          .update({
            "status": "live",
            "dutyStatus": "on_duty",
            "checkedInAt": FieldValue.serverTimestamp(),
            "attendanceStatus": "pending",
          });
    } catch (e) {
      debugPrint("CHECK IN ERROR: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final waiterId = auth.currentUser?.uid;

    if (waiterId == null) {
      return const Scaffold(
        body: Center(child: Text("User not authenticated")),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FC),
      appBar: AppBar(
        backgroundColor: const Color.fromARGB(255, 255, 255, 255),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Color(0xFF003EC7)),
          onPressed: () {
            WaiterProfileTab();
          },
        ),
        title: Center(
          child: const Text(
            'Waket',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF003EC7),
              letterSpacing: 0.5,
            ),
          ),
        ),
        actions: [
          StreamBuilder<QuerySnapshot>(
            stream: firestore
                .collection('waiter_notifications')
                .where('waiterId', isEqualTo: waiterId)
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, notifSnapshot) {
              int unreadCount = notifSnapshot.hasData
                  ? notifSnapshot.data!.docs.length
                  : 0;

              return Padding(
                padding: const EdgeInsets.only(right: 20.0),
                child: IconButton(
                  icon: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text(
                      '$unreadCount',
                      style: const TextStyle(fontSize: 10),
                    ),
                    backgroundColor: Colors.red,
                    child: const Icon(
                      Icons.notifications_outlined,
                      color: Color(0xFF1A1C1E),
                    ),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const WaiterNotificationsScreen(),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE2E2E5), height: 1),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _assignmentStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text(snapshot.error.toString()));
          }

          final docs = snapshot.data?.docs ?? [];

          Map<String, dynamic>? todayDuty;
          List<Map<String, dynamic>> dutyHistory = [];
          List<QueryDocumentSnapshot> upcoming = [];

          int completedDutiesCount = 0;

          for (final doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            data["assignmentId"] = doc.id;

            final status = (data["status"] ?? "").toString().toLowerCase();

            if (data["eventDate"] == null) {
              continue;
            }

            if (status == "completed") {
              dutyHistory.add(data);
              completedDutiesCount++;
              continue;
            }

            if (status == "accepted" || status == "live") {
              upcoming.add(doc);
            }
          }

          upcoming.sort((a, b) {
            final dataA = a.data() as Map<String, dynamic>;
            final dataB = b.data() as Map<String, dynamic>;

            return getEventStartDateTime(
              dataA["eventDate"],
              dataA["startTime"] ?? "12:00 AM",
            ).compareTo(
              getEventStartDateTime(
                dataB["eventDate"],
                dataB["startTime"] ?? "12:00 AM",
              ),
            );
          });

          if (upcoming.isNotEmpty) {
            QueryDocumentSnapshot selected = upcoming.first;

            for (final item in upcoming) {
              final d = item.data() as Map<String, dynamic>;
              if (d["dutyStatus"] == "on_duty") {
                selected = item;
                break;
              }
            }

            todayDuty = selected.data() as Map<String, dynamic>;
            todayDuty["assignmentId"] = selected.id;
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {});
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // WELCOME CARD
                  StreamBuilder<DocumentSnapshot>(
                    stream: firestore
                        .collection('users')
                        .doc(waiterId)
                        .snapshots(),
                    builder: (context, userSnapshot) {
                      if (!userSnapshot.hasData) {
                        return const SizedBox.shrink();
                      }

                      final userData =
                          userSnapshot.data?.data() as Map<String, dynamic>? ??
                          {};
                      final name = userData['name'] ?? 'Waiter';
                      final jobTitle =
                          userData['jobTitle'] ?? 'Service Professional';
                      final location =
                          userData['location'] ?? 'Location not set';
                      final photoUrl = userData['profileImageUrl'] ?? '';
                      final rating = userData['rating']?.toString() ?? '4.9';

                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color.fromARGB(255, 245, 241, 235),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey.shade200),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 70,
                              height: 70,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(
                                    0xFF003EC7,
                                  ).withOpacity(0.2),
                                  width: 3,
                                ),
                                image: DecorationImage(
                                  image: photoUrl.isNotEmpty
                                      ? NetworkImage(photoUrl)
                                      : const NetworkImage(
                                          'https://i.pravatar.cc/100?img=11',
                                        ),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1F2024),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    jobTitle,
                                    style: const TextStyle(
                                      color: Color(0xFF737688),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on,
                                        size: 14,
                                        color: Color(0xFF003EC7),
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          location,
                                          style: const TextStyle(
                                            color: Color(0xFF737688),
                                            fontSize: 12,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.star,
                                        size: 14,
                                        color: Colors.amber,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        rating,
                                        style: const TextStyle(
                                          color: Color(0xFF1F2024),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: Icon(
                                          Icons.circle,
                                          size: 4,
                                          color: Color(0xFFD1D1D6),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.check_circle_outline,
                                        size: 14,
                                        color: Colors.green,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        "$completedDutiesCount Duties Done",
                                        style: const TextStyle(
                                          color: Color(0xFF1F2024),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),

                  // ==========================
                  // TODAY'S DUTY HEADER
                  // ==========================
                  Row(
                    children: [
                      const Icon(
                        Icons.assignment_outlined,
                        color: Color(0xFF003EC7),
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "Today's Duty",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1C1E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ==========================
                  // EXACT TODAY'S DUTY CARD
                  // ==========================
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0052FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: todayDuty == null
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Text(
                                "No Upcoming Duty",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                        : (() {
                            final status = (todayDuty?["status"] ?? "")
                                .toString()
                                .toLowerCase();
                            final dutyStatus = (todayDuty?["dutyStatus"] ?? "")
                                .toString()
                                .toLowerCase();

                            if (status == "cancelled" ||
                                status == "absent" ||
                                status == "terminated" ||
                                dutyStatus == "absent" ||
                                dutyStatus == "terminated") {
                              return Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Colors.red.shade200,
                                  ),
                                ),
                                child: const Column(
                                  children: [
                                    Icon(
                                      Icons.warning_amber_rounded,
                                      color: Colors.red,
                                      size: 32,
                                    ),
                                    SizedBox(height: 8),
                                    Text(
                                      "This duty was cancelled, updated, or marked absent by the vendor.",
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              );
                            }

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 50,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.restaurant,
                                        color: Colors.white,
                                        size: 24,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  todayDuty?["dutyStatus"] ==
                                                          "on_duty"
                                                      ? "ON DUTY"
                                                      : "UPCOMING",
                                                  style: const TextStyle(
                                                    color: Color.fromARGB(
                                                      255,
                                                      249,
                                                      42,
                                                      11,
                                                    ),
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                DateFormat("MMM dd, yyyy")
                                                    .format(
                                                      (todayDuty?["eventDate"]
                                                              as Timestamp)
                                                          .toDate(),
                                                    )
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            todayDuty?["eventName"] ??
                                                "Event Name",
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                              height: 1.2,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              const Icon(
                                                Icons.location_on_outlined,
                                                size: 14,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  todayDuty?["location"] ?? "",
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.white,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // ==========================
                                // CLICKABLE SMALL GOOGLE MAP PREVIEW
                                // ==========================
                                GestureDetector(
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            LiveLocationScreen(
                                              eventData: todayDuty!,
                                            ),
                                      ),
                                    );
                                  },
                                  child: Container(
                                    height: 160,
                                    width: double.infinity,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.white30),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: GoogleMap(
                                        initialCameraPosition: CameraPosition(
                                          target: LatLng(
                                            (todayDuty?["latitude"] as num?)
                                                    ?.toDouble() ??
                                                28.6139,
                                            (todayDuty?["longitude"] as num?)
                                                    ?.toDouble() ??
                                                77.2090,
                                          ),
                                          zoom: 15,
                                        ),
                                        markers: {
                                          Marker(
                                            markerId: const MarkerId(
                                              'event_venue_pin',
                                            ),
                                            position: LatLng(
                                              (todayDuty?["latitude"] as num?)
                                                      ?.toDouble() ??
                                                  28.6139,
                                              (todayDuty?["longitude"] as num?)
                                                      ?.toDouble() ??
                                                  77.2090,
                                            ),
                                          ),
                                        },
                                        zoomControlsEnabled: false,
                                        myLocationEnabled: true,
                                        // Disable map gestures so tapping passes through to the GestureDetector
                                        zoomGesturesEnabled: false,
                                        scrollGesturesEnabled: false,
                                        tiltGesturesEnabled: false,
                                        rotateGesturesEnabled: false,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'START TIME',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.white70,
                                            letterSpacing: 0.5,
                                          ),
                                        ),
                                        Text(
                                          todayDuty?["startTime"] ?? "12:00 AM",
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (todayDuty?["dutyStatus"] !=
                                        "on_duty") ...{
                                      () {
                                        final eventTime = getEventStartDateTime(
                                          todayDuty!["eventDate"],
                                          todayDuty["startTime"] ?? "12:00 AM",
                                        );
                                        final countdown = eventTime.difference(
                                          DateTime.now(),
                                        );

                                        return Row(
                                          children: [
                                            const BlinkingDot(
                                              color: Colors.orangeAccent,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              countdown.isNegative
                                                  ? "Event Started"
                                                  : "Starts in: ${countdown.inHours.toString().padLeft(2, '0')}:${(countdown.inMinutes % 60).toString().padLeft(2, '0')}:${(countdown.inSeconds % 60).toString().padLeft(2, '0')}",
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w500,
                                              ),
                                            ),
                                          ],
                                        );
                                      }(),
                                    } else ...[
                                      const Row(
                                        children: [
                                          BlinkingDot(color: Color(0xFF4ADE80)),
                                          SizedBox(width: 6),
                                          Text(
                                            'Duty in Progress',
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 24),
                                SizedBox(
                                  width: double.infinity,
                                  height: 48,
                                  child: ElevatedButton(
                                    onPressed:
                                        todayDuty?["dutyStatus"] == "on_duty"
                                        ? null
                                        : (canCheckIn(todayDuty!)
                                              ? () async {
                                                  await checkInDuty(todayDuty!);
                                                }
                                              : null),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color.fromARGB(
                                        255,
                                        87,
                                        87,
                                        243,
                                      ),
                                      disabledBackgroundColor: Colors.white
                                          .withOpacity(0.5),
                                      disabledForegroundColor: const Color(
                                        0xFF003EC7,
                                      ).withOpacity(0.5),
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                    child: Text(
                                      todayDuty?["dutyStatus"] == "on_duty"
                                          ? "ATTENDANCE MARKED"
                                          : (canCheckIn(todayDuty!)
                                                ? "MARK ATTENDANCE"
                                                : () {
                                                    final eventDt =
                                                        getEventStartDateTime(
                                                          todayDuty!["eventDate"],
                                                          todayDuty["startTime"] ??
                                                              "12:00 AM",
                                                        );
                                                    final dateStr = DateFormat(
                                                      "MMM d",
                                                    ).format(eventDt);
                                                    return "AVAILABLE ON $dateStr AT ${todayDuty["startTime"]}";
                                                  }()),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  height: 44,
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              EventDetailsScreen(
                                                eventId: todayDuty!["eventId"],
                                                assignmentId:
                                                    todayDuty["assignmentId"],
                                                eventData: todayDuty,
                                              ),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.info_outline,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                    label: const Text(
                                      "VIEW EVENT DETAILS",
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: Colors.white70,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          })(),
                  ),

                  const SizedBox(height: 24),

                  // ==========================
                  // MONTHLY REPORT SUMMARY
                  // ==========================
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.grey.shade200,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 15,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFF003EC7,
                                    ).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.insights_rounded,
                                    color: Color(0xFF003EC7),
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "Monthly Report",
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF1A1C1E),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      DateFormat(
                                        'MMMM yyyy',
                                      ).format(DateTime.now()),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                "Analytics",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        const Divider(height: 1, color: Color(0xFFF0F0F3)),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                title: "Total Duties",
                                value: docs.length.toString(),
                                icon: Icons.assignment_outlined,
                                color: Colors.blue,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                title: "Completed",
                                value: docs
                                    .where(
                                      (d) =>
                                          (d.data()
                                              as Map<
                                                String,
                                                dynamic
                                              >)["status"] ==
                                          "completed",
                                    )
                                    .length
                                    .toString(),
                                icon: Icons.check_circle_outline_rounded,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMetricCard(
                                title: "Live Duties",
                                value: docs
                                    .where(
                                      (d) =>
                                          (d.data()
                                              as Map<
                                                String,
                                                dynamic
                                              >)["dutyStatus"] ==
                                          "on_duty",
                                    )
                                    .length
                                    .toString(),
                                icon: Icons.bolt_rounded,
                                color: Colors.orange,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildMetricCard(
                                title: "Accepted",
                                value: docs
                                    .where(
                                      (d) =>
                                          (d.data()
                                              as Map<
                                                String,
                                                dynamic
                                              >)["status"] ==
                                          "accepted",
                                    )
                                    .length
                                    .toString(),
                                icon: Icons.event_available_rounded,
                                color: Colors.purple,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ==========================
                  // DUTY HISTORY
                  // ==========================
                  Row(
                    children: [
                      const Icon(
                        Icons.history,
                        color: Color(0xFF003EC7),
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "Duty History",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1C1E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (dutyHistory.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFE2E2E5)),
                      ),
                      child: const Center(
                        child: Text(
                          "No Completed Duty",
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: dutyHistory.length,
                      itemBuilder: (context, index) {
                        final duty = dutyHistory[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFE2E2E5)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE5EDFF),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF003EC7),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      duty["eventName"] ?? "Event",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                        color: Color(0xFF1A1C1E),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      "${duty["vendorName"] ?? ""}\n${duty["location"] ?? ""}",
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF434656),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                "₹${duty["waiterRate"] ?? 0}",
                                style: const TextStyle(
                                  color: Color(0xFF003EC7),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required MaterialColor color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.shade50.withOpacity(0.6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.shade100, width: 1),
      ),
      child: Row(
        children: [
          Icon(icon, color: color.shade700, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: color.shade800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color.shade900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class LiveLocationScreen extends StatefulWidget {
  final Map<String, dynamic> eventData;

  const LiveLocationScreen({super.key, required this.eventData});

  @override
  State<LiveLocationScreen> createState() => _LiveLocationScreenState();
}

class _LiveLocationScreenState extends State<LiveLocationScreen> {
  late IO.Socket _socket;
  GoogleMapController? _mapController;
  LatLng _currentLocation = const LatLng(28.6139, 77.2090);
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _initSocketConnection();
    _startGpsTracking();
  }

  void _initSocketConnection() {
    _socket = IO.io('https://your-backend-server.com', <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true,
    });
  }

  void _startGpsTracking() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return;
    }

    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((Position position) {
      LatLng pos = LatLng(position.latitude, position.longitude);

      if (mounted) {
        setState(() {
          _currentLocation = pos;
          _markers = {
            Marker(
              markerId: const MarkerId('waiter_live_pos'),
              position: pos,
              infoWindow: const InfoWindow(title: 'My Live Location'),
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueAzure,
              ),
            ),
          };
        });
      }

      _socket.emit('update_waiter_location', {
        'latitude': position.latitude,
        'longitude': position.longitude,
      });

      _mapController?.animateCamera(CameraUpdate.newLatLng(pos));
    });
  }

  @override
  void dispose() {
    _socket.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Live Location Stream')),
      body: GoogleMap(
        onMapCreated: (controller) => _mapController = controller,
        initialCameraPosition: CameraPosition(
          target: _currentLocation,
          zoom: 15,
        ),
        markers: _markers,
        myLocationEnabled: true,
        myLocationButtonEnabled: true,
      ),
    );
  }
}

class BlinkingDot extends StatefulWidget {
  final Color color;
  const BlinkingDot({super.key, required this.color});

  @override
  State<BlinkingDot> createState() => _BlinkingDotState();
}

class _BlinkingDotState extends State<BlinkingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}
