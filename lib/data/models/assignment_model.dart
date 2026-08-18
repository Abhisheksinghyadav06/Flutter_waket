import 'package:cloud_firestore/cloud_firestore.dart';

class AssignmentModel {
  final String assignmentId;

  final String eventId;
  final String eventName;

  final String vendorId;
  final String vendorName;

  final String waiterId;
  final String waiterName;

  final String phone;

  final String category;
  final String location;

  final DateTime eventDate;

  final String startTime;
  final String endTime;

  final int waiterRate;

  final String status;

  final String paymentStatus;

  final DateTime? assignedAt;
  final DateTime? respondedAt;
  final DateTime? acceptedAt;
  final DateTime? rejectedAt;

  final DateTime? checkedInAt;
  final DateTime? checkedOutAt;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  AssignmentModel({
    required this.assignmentId,
    required this.eventId,
    required this.eventName,
    required this.vendorId,
    required this.vendorName,
    required this.waiterId,
    required this.waiterName,
    required this.phone,
    required this.category,
    required this.location,
    required this.eventDate,
    required this.startTime,
    required this.endTime,
    required this.waiterRate,
    required this.status,
    required this.paymentStatus,
    this.assignedAt,
    this.respondedAt,
    this.acceptedAt,
    this.rejectedAt,
    this.checkedInAt,
    this.checkedOutAt,
    this.createdAt,
    this.updatedAt,
  });

  factory AssignmentModel.fromMap(Map<String, dynamic> map, String id) {
    DateTime? parseTimestamp(dynamic value) {
      if (value == null) return null;

      if (value is Timestamp) {
        return value.toDate();
      }

      return null;
    }

    return AssignmentModel(
      assignmentId: map["assignmentId"] ?? id,

      eventId: map["eventId"] ?? "",
      eventName: map["eventName"] ?? "",

      vendorId: map["vendorId"] ?? "",
      vendorName: map["vendorName"] ?? "",

      waiterId: map["waiterId"] ?? "",
      waiterName: map["waiterName"] ?? "",

      phone: map["phone"] ?? "",

      category: map["category"] ?? "",
      location: map["location"] ?? "",

      eventDate: (map["eventDate"] as Timestamp).toDate(),

      startTime: map["startTime"] ?? "",
      endTime: map["endTime"] ?? "",

      waiterRate: map["waiterRate"] ?? 0,

      status: map["status"] ?? "pending",

      paymentStatus: map["paymentStatus"] ?? "pending",

      assignedAt: parseTimestamp(map["assignedAt"]),
      respondedAt: parseTimestamp(map["respondedAt"]),
      acceptedAt: parseTimestamp(map["acceptedAt"]),
      rejectedAt: parseTimestamp(map["rejectedAt"]),
      checkedInAt: parseTimestamp(map["checkedInAt"]),
      checkedOutAt: parseTimestamp(map["checkedOutAt"]),
      createdAt: parseTimestamp(map["createdAt"]),
      updatedAt: parseTimestamp(map["updatedAt"]),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      "assignmentId": assignmentId,

      "eventId": eventId,
      "eventName": eventName,

      "vendorId": vendorId,
      "vendorName": vendorName,

      "waiterId": waiterId,
      "waiterName": waiterName,

      "phone": phone,

      "category": category,
      "location": location,

      "eventDate": Timestamp.fromDate(eventDate),

      "startTime": startTime,
      "endTime": endTime,

      "waiterRate": waiterRate,

      "status": status,

      "paymentStatus": paymentStatus,

      "assignedAt": assignedAt == null ? null : Timestamp.fromDate(assignedAt!),

      "respondedAt": respondedAt == null
          ? null
          : Timestamp.fromDate(respondedAt!),

      "acceptedAt": acceptedAt == null ? null : Timestamp.fromDate(acceptedAt!),

      "rejectedAt": rejectedAt == null ? null : Timestamp.fromDate(rejectedAt!),

      "checkedInAt": checkedInAt == null
          ? null
          : Timestamp.fromDate(checkedInAt!),

      "checkedOutAt": checkedOutAt == null
          ? null
          : Timestamp.fromDate(checkedOutAt!),

      "createdAt": createdAt == null ? null : Timestamp.fromDate(createdAt!),

      "updatedAt": updatedAt == null ? null : Timestamp.fromDate(updatedAt!),
    };
  }
}
