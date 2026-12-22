import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:waket/features/vendor/screens/staff_management_screen.dart';

import 'package:waket/providers/auth_provider.dart';
import 'package:waket/providers/vendor_provider.dart';

import '../../../data/models/event_model.dart';

import 'live_duty_dashboard.dart';
import 'event_report_screen.dart';

class VendorEventsScreen extends StatefulWidget {
  const VendorEventsScreen({super.key});

  @override
  State<VendorEventsScreen> createState() => _VendorEventsScreenState();
}

class _VendorEventsScreenState extends State<VendorEventsScreen> {
  String _selectedFilter = "ALL";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FC),
      appBar: AppBar(
        title: const Text(
          'Events Control',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFF1F2024),
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(50),
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _buildFilterChip("ALL"),
                const SizedBox(width: 8),
                _buildFilterChip("UPCOMING"),
                const SizedBox(width: 8),
                _buildFilterChip("LIVE"),
                const SizedBox(width: 8),
                _buildFilterChip("COMPLETED"),
              ],
            ),
          ),
        ),
      ),
      body: Consumer2<AuthProvider, VendorProvider>(
        builder: (context, authProvider, vendorProvider, child) {
          final vendorId = authProvider.currentUser?.uid;

          if (vendorId == null) {
            return const Center(child: Text("Vendor not logged in"));
          }

          return StreamBuilder<List<EventModel>>(
            stream: vendorProvider.getVendorEvents(vendorId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(child: Text(snapshot.error.toString()));
              }

              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Center(
                  child: Text(
                    "No Events Found",
                    style: TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                );
              }

              List<EventModel> events = snapshot.data!;

              // Sort events by date descending
              events.sort((a, b) => b.eventDate.compareTo(a.eventDate));

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: events.length,
                itemBuilder: (context, index) {
                  final event = events[index];

                  // Wrap each card in a StreamBuilder tracking event assignments for strict status control
                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('event_assignments')
                        .where('eventId', isEqualTo: event.id)
                        .snapshots(),
                    builder: (context, assignmentSnapshot) {
                      bool hasPendingApproval = false;
                      bool hasActiveLive = false;
                      bool hasAnyAssignments = false;
                      bool allFinalized = true;

                      if (assignmentSnapshot.hasData) {
                        final docs = assignmentSnapshot.data!.docs;
                        hasAnyAssignments = docs.isNotEmpty;

                        for (var doc in docs) {
                          final data = doc.data() as Map<String, dynamic>;
                          final dutyStatus =
                              (data['dutyStatus'] ?? data['status'] ?? '')
                                  .toString()
                                  .toLowerCase();
                          final attendance = (data['attendanceStatus'] ?? '')
                              .toString()
                              .toLowerCase();

                          if (dutyStatus == 'waiting_approval' ||
                              attendance == 'pending' ||
                              dutyStatus == 'on_duty') {
                            hasPendingApproval = true;
                            allFinalized = false;
                          }
                          if (dutyStatus == 'on_duty' || dutyStatus == 'live') {
                            hasActiveLive = true;
                          }
                          if (attendance == 'pending') {
                            allFinalized = false;
                          }
                        }
                      }

                      // Compute view state category for filtering
                      String computedStatus = "upcoming";
                      if (hasPendingApproval) {
                        computedStatus = "pending_approval";
                      } else if (hasAnyAssignments && allFinalized) {
                        computedStatus = "completed";
                      } else if (hasActiveLive) {
                        computedStatus = "live";
                      }

                      if (_selectedFilter != "ALL") {
                        if (_selectedFilter == "COMPLETED" &&
                            computedStatus != "completed") {
                          return const SizedBox.shrink();
                        }
                        if (_selectedFilter == "LIVE" &&
                            computedStatus != "live" &&
                            computedStatus != "pending_approval") {
                          return const SizedBox.shrink();
                        }
                        if (_selectedFilter == "UPCOMING" &&
                            computedStatus != "upcoming") {
                          return const SizedBox.shrink();
                        }
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _buildEventCard(
                          context,
                          event,
                          hasPendingApproval,
                          hasActiveLive,
                          allFinalized && hasAnyAssignments,
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String label) {
    final isSelected = _selectedFilter == label;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = label;
        });
      },
      selectedColor: const Color(0xFF003EC7),
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : Colors.black87,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      backgroundColor: Colors.grey.shade100,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }

  Widget _buildEventCard(
    BuildContext context,
    EventModel event,
    bool hasPendingApproval,
    bool hasActiveLive,
    bool isFullyCompleted,
  ) {
    Color statusColor;
    String statusLabel;
    String actionText;
    String mode;

    if (hasPendingApproval) {
      // Rule: If any single waiter is left un-approved or pending attendance, show warning state
      statusLabel = "WAITING FOR ATTENDANCE";
      statusColor = Colors.orange.shade800;
      actionText = "FINALIZE ATTENDANCE";
      mode = "live_duty";
    } else if (isFullyCompleted) {
      // Rule: Only turns to report review when absolutely all staff are finalized
      statusLabel = "COMPLETED";
      statusColor = const Color.fromARGB(255, 240, 197, 5);
      actionText = "REVIEW REPORTS";
      mode = "report";
    } else if (hasActiveLive) {
      statusLabel = "LIVE";
      statusColor = Colors.green;
      actionText = "MANAGE DUTY";
      mode = "live_duty";
    } else {
      statusLabel = "UPCOMING";
      statusColor = const Color(0xFFE65100);
      actionText = "ASSIGN STAFF";
      mode = "assign";
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: hasPendingApproval
              ? Colors.orange.shade300
              : Colors.grey.shade200,
          width: hasPendingApproval ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    hasActiveLive && !hasPendingApproval
                        ? BlinkingLiveBadge(
                            text: statusLabel,
                            color: statusColor,
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                    Text(
                      "${event.eventDate.day}/${event.eventDate.month}/${event.eventDate.year}",
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.grey,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  event.eventName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Divider(height: 25),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "₹${event.waiterRate}/Duty",
                      style: const TextStyle(
                        color: Color(0xFF003EC7),
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      "${event.assignedCount}/${event.waiterRequired} Assigned",
                      style: const TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                if (mode == "report") {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          EventReportScreen(eventId: event.id!),
                    ),
                  );
                } else if (mode == "live_duty") {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          LiveDutyDashboard(eventId: event.id!),
                    ),
                  );
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          StaffManagementScreen(initialTab: 0, event: event),
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: mode == "report"
                    ? const Color(0xFFF3F3F6)
                    : (hasPendingApproval
                          ? Colors.orange.shade50
                          : (hasActiveLive
                                ? Colors.green.shade50
                                : const Color(0xFFFFE0B2))),
                foregroundColor: mode == "report"
                    ? Colors.black87
                    : (hasPendingApproval
                          ? Colors.orange.shade900
                          : (hasActiveLive
                                ? Colors.green.shade700
                                : const Color(0xFFE65100))),
                elevation: 0,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(12),
                    bottomRight: Radius.circular(12),
                  ),
                ),
              ),
              child: Text(
                actionText,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BlinkingLiveBadge extends StatefulWidget {
  final String text;
  final Color color;

  const BlinkingLiveBadge({super.key, required this.text, required this.color});

  @override
  State<BlinkingLiveBadge> createState() => _BlinkingLiveBadgeState();
}

class _BlinkingLiveBadgeState extends State<BlinkingLiveBadge>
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.circle, color: Colors.white, size: 8),
            const SizedBox(width: 4),
            Text(
              widget.text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
