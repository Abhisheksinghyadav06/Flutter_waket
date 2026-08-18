import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/theme/app_theme.dart';

class EventReportScreen extends StatefulWidget {
  final String eventId;

  const EventReportScreen({super.key, required this.eventId});

  @override
  State<EventReportScreen> createState() => _EventReportScreenState();
}

class _EventReportScreenState extends State<EventReportScreen> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;

  // Track local rating and note inputs per assignment ID
  final Map<String, double> _selectedRatings = {};
  final Map<String, TextEditingController> _notesControllers = {};

  @override
  void dispose() {
    for (var controller in _notesControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _getController(String assignmentId) {
    if (!_notesControllers.containsKey(assignmentId)) {
      _notesControllers[assignmentId] = TextEditingController();
    }
    return _notesControllers[assignmentId]!;
  }

  Stream<DocumentSnapshot> getEventData() {
    return firestore.collection("events").doc(widget.eventId).snapshots();
  }

  Stream<QuerySnapshot> getAssignments() {
    return firestore
        .collection("event_assignments")
        .where("eventId", isEqualTo: widget.eventId)
        .snapshots();
  }

  // Handle rating submission, update global user document, and log review feedback
  Future<void> _submitWaiterReview(
    String assignmentId,
    String waiterId,
    double rating,
    String note,
  ) async {
    if (waiterId.isEmpty) return;

    try {
      final userRef = firestore.collection('users').doc(waiterId);

      // 1. Update waiter's global moving average rating
      await firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(userRef);

        double currentRating = rating;
        int totalReviews = 1;

        if (snapshot.exists) {
          final data = snapshot.data() as Map<String, dynamic>;
          final oldRating = (data['rating'] ?? 5.0) as num;
          final oldTotalReviews = (data['totalReviews'] ?? 0) as num;

          totalReviews = oldTotalReviews.toInt() + 1;
          currentRating =
              ((oldRating * oldTotalReviews.toInt()) + rating) / totalReviews;
        }

        transaction.set(userRef, {
          'rating': double.parse(currentRating.toStringAsFixed(1)),
          'totalReviews': totalReviews,
        }, SetOptions(merge: true));
      });

      // 2. Save detailed feedback review to waiter_ratings for their profile dashboard
      await firestore.collection('waiter_ratings').add({
        'waiterId': waiterId,
        'eventId': widget.eventId,
        'rating': rating,
        'note': note.trim().isEmpty
            ? 'No specific comments provided.'
            : note.trim(),
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 3. Mark this assignment as rated so UI reflects it
      await firestore.collection('event_assignments').doc(assignmentId).update({
        'isRated': true,
        'assignedRating': rating,
        'performanceNote': note.trim(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Performance review submitted successfully!"),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      debugPrint("Rating Error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Failed to submit rating: $e"),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9FC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.primary),
        title: const Text(
          "Event Report & Performance",
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: getEventData(),
        builder: (context, eventSnapshot) {
          if (eventSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!eventSnapshot.hasData || !eventSnapshot.data!.exists) {
            return const Center(child: Text("Event not found"));
          }

          final event = eventSnapshot.data!.data() as Map<String, dynamic>;

          return StreamBuilder<QuerySnapshot>(
            stream: getAssignments(),
            builder: (context, assignmentSnapshot) {
              int totalWorkers = 0;
              int presentWorkers = 0;
              int absentWorkers = 0;

              if (assignmentSnapshot.hasData) {
                totalWorkers = assignmentSnapshot.data!.docs.length;

                for (var doc in assignmentSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  final attendance =
                      (data["attendanceStatus"] ?? data["attendance"] ?? "")
                          .toString()
                          .toLowerCase();

                  if (attendance == "present") {
                    presentWorkers++;
                  } else if (attendance == "absent") {
                    absentWorkers++;
                  }
                }
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeaderCard(event),
                    const SizedBox(height: 20),
                    const Text(
                      "Performance Summary",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _buildReportBox(
                          "Workers",
                          "$totalWorkers",
                          Icons.groups,
                        ),
                        const SizedBox(width: 10),
                        _buildReportBox(
                          "Present",
                          "$presentWorkers",
                          Icons.check_circle,
                        ),
                        const SizedBox(width: 10),
                        _buildReportBox(
                          "Absent",
                          "$absentWorkers",
                          Icons.cancel,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _buildMoneyCard(event),
                    const SizedBox(height: 20),
                    const Text(
                      "Assigned Team & Ratings",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildAssignedWorkers(assignmentSnapshot),
                    const SizedBox(height: 40),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHeaderCard(Map<String, dynamic> event) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            event["eventName"] ?? "Event",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.location_on, size: 18, color: Colors.grey),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  event["location"] ?? "Location",
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.category, size: 18, color: Colors.grey),
              const SizedBox(width: 5),
              Text(event["category"] ?? "Event"),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReportBox(String title, String value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            Text(
              title,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoneyCard(Map<String, dynamic> event) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFDDE1FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Event Earnings / Budget",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "₹${event["estimatedBudget"] ?? event["totalEarning"] ?? 0}",
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignedWorkers(AsyncSnapshot<QuerySnapshot> snapshot) {
    if (!snapshot.hasData) {
      return const Center(child: CircularProgressIndicator());
    }

    if (snapshot.data!.docs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        child: const Text("No workers assigned"),
      );
    }

    return Column(
      children: snapshot.data!.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        final assignmentId = doc.id;
        final waiterName = data["waiterName"] ?? "Waiter";
        final waiterId = data["waiterId"] ?? "";
        final attendance =
            (data["attendanceStatus"] ?? data["attendance"] ?? "Pending")
                .toString();

        final bool isRated = data["isRated"] ?? false;
        double currentRating =
            _selectedRatings[assignmentId] ?? (data["assignedRating"] ?? 5.0);
        final notesController = _getController(assignmentId);
        if (data["performanceNote"] != null && notesController.text.isEmpty) {
          notesController.text = data["performanceNote"];
        }

        Color badgeColor = Colors.orange;
        if (attendance.toLowerCase() == "present") badgeColor = Colors.green;
        if (attendance.toLowerCase() == "absent") badgeColor = Colors.red;

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(
                      backgroundColor: Color(0xFFE5EDFF),
                      child: Icon(Icons.person, color: AppColors.primary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            waiterName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "Phone: ${data["phone"] ?? "N/A"}",
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        attendance.toUpperCase(),
                        style: TextStyle(
                          color: badgeColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                if (attendance.toLowerCase() == "present") ...[
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          "Performance Rating:",
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.black87,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(5, (starIndex) {
                          return IconButton(
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.symmetric(horizontal: 1),
                            icon: Icon(
                              starIndex < currentRating
                                  ? Icons.star
                                  : Icons.star_border,
                              color: Colors.amber,
                              size: 20,
                            ),
                            onPressed: isRated
                                ? null
                                : () {
                                    setState(() {
                                      _selectedRatings[assignmentId] =
                                          (starIndex + 1).toDouble();
                                    });
                                  },
                          );
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: notesController,
                    enabled: !isRated,
                    decoration: InputDecoration(
                      labelText: "Performance Notes / Feedback",
                      hintText: "E.g., Punctual, professional with guests",
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: isRated
                          ? null
                          : () {
                              _submitWaiterReview(
                                assignmentId,
                                waiterId,
                                currentRating,
                                notesController.text,
                              );
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor: Colors.grey.shade300,
                        foregroundColor: Colors.white,
                        disabledForegroundColor: Colors.grey.shade700,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        isRated ? "Review Submitted" : "Submit Review & Rating",
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
