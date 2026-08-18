import 'package:cloud_firestore/cloud_firestore.dart';

class EventAssignmentModel {
  final String assignmentId;
  final String eventId;
  final String vendorId;
  final String waiterId;

  // assigned | accepted | rejected | on_duty | completed
  final String status;

  final DateTime assignedAt;
  final DateTime? acceptedAt;
  final DateTime? checkedInAt;
  final DateTime? checkedOutAt;

  // Payment
  final int paymentAmount;

  // unpaid | pending | paid
  final String paymentStatus;

  // cash | upi | bank | wallet
  final String paymentMethod;

  // Optional payment details
  final String paymentTransactionId;
  final DateTime? paymentPaidAt;

  // Remarks
  final String vendorRemark;
  final String waiterRemark;

  EventAssignmentModel({
    required this.assignmentId,
    required this.eventId,
    required this.vendorId,
    required this.waiterId,
    this.status = "assigned",
    required this.assignedAt,
    this.acceptedAt,
    this.checkedInAt,
    this.checkedOutAt,
    this.paymentAmount = 0,
    this.paymentStatus = "unpaid",
    this.paymentMethod = "",
    this.paymentTransactionId = "",
    this.paymentPaidAt,
    this.vendorRemark = "",
    this.waiterRemark = "",
  });

  Map<String, dynamic> toMap() {
    return {
      "assignmentId": assignmentId,
      "eventId": eventId,
      "vendorId": vendorId,
      "waiterId": waiterId,
      "status": status,
      "assignedAt": Timestamp.fromDate(assignedAt),
      "acceptedAt": acceptedAt != null ? Timestamp.fromDate(acceptedAt!) : null,
      "checkedInAt": checkedInAt != null
          ? Timestamp.fromDate(checkedInAt!)
          : null,
      "checkedOutAt": checkedOutAt != null
          ? Timestamp.fromDate(checkedOutAt!)
          : null,
      "paymentAmount": paymentAmount,
      "paymentStatus": paymentStatus,
      "paymentMethod": paymentMethod,
      "paymentTransactionId": paymentTransactionId,
      "paymentPaidAt": paymentPaidAt != null
          ? Timestamp.fromDate(paymentPaidAt!)
          : null,
      "vendorRemark": vendorRemark,
      "waiterRemark": waiterRemark,
    };
  }

  factory EventAssignmentModel.fromMap(
    Map<String, dynamic> map,
    String documentId,
  ) {
    return EventAssignmentModel(
      assignmentId: map["assignmentId"] ?? documentId,
      eventId: map["eventId"] ?? "",
      vendorId: map["vendorId"] ?? "",
      waiterId: map["waiterId"] ?? "",
      status: map["status"] ?? "assigned",
      assignedAt: (map["assignedAt"] as Timestamp).toDate(),
      acceptedAt: map["acceptedAt"] != null
          ? (map["acceptedAt"] as Timestamp).toDate()
          : null,
      checkedInAt: map["checkedInAt"] != null
          ? (map["checkedInAt"] as Timestamp).toDate()
          : null,
      checkedOutAt: map["checkedOutAt"] != null
          ? (map["checkedOutAt"] as Timestamp).toDate()
          : null,
      paymentAmount: map["paymentAmount"] ?? 0,
      paymentStatus: map["paymentStatus"] ?? "unpaid",
      paymentMethod: map["paymentMethod"] ?? "",
      paymentTransactionId: map["paymentTransactionId"] ?? "",
      paymentPaidAt: map["paymentPaidAt"] != null
          ? (map["paymentPaidAt"] as Timestamp).toDate()
          : null,
      vendorRemark: map["vendorRemark"] ?? "",
      waiterRemark: map["waiterRemark"] ?? "",
    );
  }
}
