import 'package:cloud_firestore/cloud_firestore.dart';

class EventModel {
  final String? id;

  final String vendorId;

  final String eventName;

  final String category;

  final String location;

  final DateTime eventDate;

  final String startTime;

  final String endTime;

  final int waiterRequired;

  final int waiterRate;

  final int estimatedBudget;

  final int assignedCount;

  final int acceptedCount;
  final int pendingCount;

  final int checkedInCount;

  final int absentCount;

  final String status;
  final int rejectedCount;

  final String eventStatus;

  final Timestamp createdAt;
  final Timestamp updatedAt;

  EventModel({
    this.id,

    required this.vendorId,

    required this.eventName,

    required this.category,

    required this.location,

    required this.eventDate,

    required this.startTime,

    required this.endTime,

    required this.waiterRequired,

    required this.waiterRate,

    required this.estimatedBudget,

    this.assignedCount = 0,

    this.acceptedCount = 0,

    this.checkedInCount = 0,

    this.absentCount = 0,
    this.rejectedCount = 0,
    this.status = "upcoming",
    this.eventStatus = "Pending",
    Timestamp? createdAt,
    Timestamp? updatedAt,
    this.pendingCount = 0,
  }) : createdAt = createdAt ?? Timestamp.now(),
       updatedAt = updatedAt ?? Timestamp.now();

  Map<String, dynamic> toMap() {
    return {
      "vendorId": vendorId,

      "eventName": eventName,

      "category": category,

      "location": location,

      "eventDate": Timestamp.fromDate(eventDate),

      "startTime": startTime,

      "endTime": endTime,

      "waiterRequired": waiterRequired,

      "waiterRate": waiterRate,

      "estimatedBudget": estimatedBudget,

      "assignedCount": assignedCount,

      "acceptedCount": acceptedCount,
      "pendingCount": pendingCount,

      "checkedInCount": checkedInCount,

      "absentCount": absentCount,

      "status": status,
      "rejectedCount": rejectedCount,
      "eventStatus": eventStatus,

      "createdAt": createdAt,
      "updatedAt": updatedAt,
    };
  }

  factory EventModel.fromMap(Map<String, dynamic> map, String documentId) {
    return EventModel(
      id: documentId,

      vendorId: map["vendorId"],

      eventName: map["eventName"],

      category: map["category"],

      location: map["location"],

      eventDate: map["eventDate"] is Timestamp
          ? (map["eventDate"] as Timestamp).toDate()
          : DateTime.now(),

      startTime: map["startTime"],

      endTime: map["endTime"],

      waiterRequired: map["waiterRequired"],

      waiterRate: map["waiterRate"],

      estimatedBudget: map["estimatedBudget"],

      assignedCount: map["assignedCount"] ?? 0,

      acceptedCount: map["acceptedCount"] ?? 0,

      checkedInCount: map["checkedInCount"] ?? 0,

      absentCount: map["absentCount"] ?? 0,

      status: map["status"] ?? "upcoming",

      createdAt: map["createdAt"] is Timestamp
          ? map["createdAt"] as Timestamp
          : Timestamp.now(),
      updatedAt: map["updatedAt"] is Timestamp
          ? map["updatedAt"]
          : Timestamp.now(),
      rejectedCount: map["rejectedCount"] ?? 0,
      eventStatus: map["eventStatus"] ?? "Pending",
      pendingCount: map["pendingCount"] ?? 0,
    );
  }
}
