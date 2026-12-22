import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'event_details_screen.dart';

class WaiterEventsScreen extends StatefulWidget {
  const WaiterEventsScreen({
    super.key,
    required assignmentId,
    required Map<String, dynamic> eventData,
    required eventId,
  });

  @override
  State<WaiterEventsScreen> createState() => _WaiterEventsScreenState();
}

class _WaiterEventsScreenState extends State<WaiterEventsScreen> {
  final List<String> timeList = ["All", "Today", "This Week", "This Month"];
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  final Color onSurfaceVariant = const Color(0xFF737688);
  final Color primaryColor = const Color(0xFF003EC7);

  String selectedTime = "All";
  String selectedStatus = "All";

  @override
  Widget build(BuildContext context) {
    final user = auth.currentUser;
    if (user == null) {
      return const Center(child: Text("Please log in"));
    }
    final waiterId = user.uid;

    return SafeArea(
      child: StreamBuilder<QuerySnapshot>(
        stream: firestore
            .collection("event_assignments")
            .where("waiterId", isEqualTo: waiterId)
            .orderBy("eventDate", descending: false)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text(snapshot.error.toString()));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.event_busy_rounded,
                    size: 54,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "No Events Assigned",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1A1C1E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Check back later for new duty assignments.",
                    style: TextStyle(fontSize: 13, color: onSurfaceVariant),
                  ),
                ],
              ),
            );
          }

          final events = snapshot.data!.docs;

          DateTime now = DateTime.now();
          DateTime today = DateTime(now.year, now.month, now.day);
          DateTime weekStart = today.subtract(Duration(days: now.weekday - 1));
          DateTime weekEnd = weekStart.add(const Duration(days: 7));

          return Column(
            children: [
              const SizedBox(height: 16),
              Text(
                "My Events",
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
              const SizedBox(height: 12),
              // TIME FILTER DROPDOWN
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: selectedTime,
                  decoration: InputDecoration(
                    labelText: "Filter by Time",
                    labelStyle: TextStyle(
                      color: onSurfaceVariant,
                      fontSize: 18,
                    ),
                    filled: true,
                    fillColor: const Color.fromARGB(255, 224, 222, 244),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: Colors.grey.shade200),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                  ),
                  items: timeList.map((time) {
                    return DropdownMenuItem(
                      value: time,
                      child: Text(time, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      selectedTime = value!;
                    });
                  },
                ),
              ),
              const SizedBox(height: 14),

              // STATUS FILTER CHIPS
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    _filterChip("All"),
                    _filterChip("Pending"),
                    _filterChip("Accepted"),
                    _filterChip("On Duty"),
                    _filterChip("Completed"),
                    _filterChip("Rejected"),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // EVENTS LIST
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  itemCount: events.length,
                  itemBuilder: (context, index) {
                    final doc = events[index];
                    final data = doc.data() as Map<String, dynamic>;
                    data["assignmentId"] = doc.id;

                    if (data["eventDate"] == null) {
                      return const SizedBox.shrink();
                    }

                    final timestampField = data["eventDate"];
                    final DateTime eventDate = timestampField is Timestamp
                        ? timestampField.toDate()
                        : DateTime.now();
                    final DateTime cleanEventDate = DateTime(
                      eventDate.year,
                      eventDate.month,
                      eventDate.day,
                    );

                    if (selectedTime == "Today") {
                      if (cleanEventDate != today) {
                        return const SizedBox.shrink();
                      }
                    } else if (selectedTime == "This Week") {
                      if (cleanEventDate.isBefore(weekStart) ||
                          cleanEventDate.isAfter(
                            weekEnd.subtract(const Duration(days: 1)),
                          )) {
                        return const SizedBox.shrink();
                      }
                    } else if (selectedTime == "This Month") {
                      if (cleanEventDate.year != now.year ||
                          cleanEventDate.month != now.month) {
                        return const SizedBox.shrink();
                      }
                    }

                    final status = (data["status"] ?? "pending")
                        .toString()
                        .toLowerCase();

                    String displayStatus = status;
                    if (status == "live" || status == "on_duty") {
                      displayStatus = "On Duty";
                    } else {
                      displayStatus = status
                          .replaceAll("_", " ")
                          .split(" ")
                          .map(
                            (e) => e.isNotEmpty
                                ? e[0].toUpperCase() + e.substring(1)
                                : "",
                          )
                          .join(" ");
                    }

                    if (selectedStatus != "All" &&
                        selectedStatus.toLowerCase() !=
                            displayStatus.toLowerCase()) {
                      return const SizedBox.shrink();
                    }

                    return _buildEventCard(data, eventDate, displayStatus);
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filterChip(String status) {
    final bool isSelected = selectedStatus == status;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(
          status,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : const Color(0xFF1A1C1E),
          ),
        ),
        selected: isSelected,
        selectedColor: primaryColor,
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: isSelected ? primaryColor : Colors.grey.shade300,
          ),
        ),
        onSelected: (value) {
          setState(() {
            selectedStatus = status;
          });
        },
      ),
    );
  }

  Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case "pending":
      case "waiting approval":
        return Colors.orange.shade700;
      case "accepted":
        return const Color(0xFF003EC7);
      case "on duty":
        return const Color(0xFF10B981);
      case "completed":
        return const Color(0xFF1F2024);
      case "rejected":
        return Colors.red.shade700;
      default:
        return Colors.black;
    }
  }

  Widget _buildEventCard(
    Map<String, dynamic> data,
    DateTime eventDate,
    String status,
  ) {
    final statusColor = getStatusColor(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    data["eventName"] ?? "Event Title",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFF1A1C1E),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildColorfulInfoRow(
              Icons.business_rounded,
              data["vendorName"] ?? "Vendor",
              const Color(0xFF003EC7),
              const Color(0xFFE5EDFF),
            ),
            const SizedBox(height: 8),
            _buildColorfulInfoRow(
              Icons.location_on_rounded,
              data["location"] ?? "Location unavailable",
              Colors.red.shade600,
              Colors.red.shade50,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildColorfulInfoRow(
                    Icons.calendar_today_rounded,
                    DateFormat("dd MMM yyyy").format(eventDate),
                    const Color(0xFF10B981),
                    const Color(0xFFE6F4EA),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildColorfulInfoRow(
                    Icons.access_time_rounded,
                    data["startTime"] ?? "Time N/A",
                    const Color(0xFFF59E0B),
                    const Color(0xFFFEF3C7),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EventDetailsScreen(
                        eventId: data["eventId"] ?? "",
                        assignmentId: data["assignmentId"] ?? "",
                        eventData: data,
                      ),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  "View Details",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorfulInfoRow(
    IconData icon,
    String text,
    Color iconColor,
    Color bgColor,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 14, color: iconColor),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFF434656),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
